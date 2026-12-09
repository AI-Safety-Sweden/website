module BlogPost exposing (BlogPost, Metadata, all, formatDate, fromSlug, markdownView)

{-| Blog posts are markdown files in content/blog/. The file name, without .md, is the post's
slug in its URL. Each file starts with front matter giving its title, date (in quotes, as "YYYY-MM-DD", or YAML turns it into something else) and a
one sentence description, which is shown in the post list and in link previews.
-}

import BackendTask exposing (BackendTask)
import BackendTask.File
import BackendTask.Glob as Glob
import Date exposing (Date)
import FatalError exposing (FatalError)
import Html exposing (Html)
import Html.Attributes as Attr
import Json.Decode as Decode
import Markdown.Block
import Markdown.Parser
import Markdown.Renderer
import Style


type alias Metadata =
    { slug : String
    , title : String
    , date : Date
    , description : String
    }


type alias BlogPost =
    { metadata : Metadata
    , body : String
    }


{-| Every post, newest first.
-}
all : BackendTask FatalError (List Metadata)
all =
    slugs
        |> BackendTask.andThen
            (\slugs2 ->
                List.map
                    (\slug ->
                        BackendTask.File.onlyFrontmatter (decodeMetadata slug) (filePath slug)
                            |> BackendTask.allowFatal
                    )
                    slugs2
                    |> BackendTask.combine
            )
        |> BackendTask.map (\posts -> List.sortBy (\metadata -> negate (Date.toRataDie metadata.date)) posts)


slugs : BackendTask FatalError (List String)
slugs =
    Glob.succeed identity
        |> Glob.match (Glob.literal "content/blog/")
        |> Glob.capture Glob.wildcard
        |> Glob.match (Glob.literal ".md")
        |> Glob.toBackendTask


fromSlug : String -> BackendTask FatalError BlogPost
fromSlug slug =
    BackendTask.File.bodyWithFrontmatter
        (\body -> decodeMetadata slug |> Decode.map (\metadata -> { metadata = metadata, body = body }))
        (filePath slug)
        |> BackendTask.allowFatal


filePath : String -> String
filePath slug =
    "content/blog/" ++ slug ++ ".md"


decodeMetadata : String -> Decode.Decoder Metadata
decodeMetadata slug =
    Decode.map3
        (\title date description -> { slug = slug, title = title, date = date, description = description })
        (Decode.field "title" Decode.string)
        (Decode.field "date" decodeDate)
        (Decode.field "description" Decode.string)


decodeDate : Decode.Decoder Date
decodeDate =
    Decode.string
        |> Decode.andThen
            (\text ->
                case Date.fromIsoString text of
                    Ok date ->
                        Decode.succeed date

                    Err error ->
                        Decode.fail error
            )


formatDate : Date -> String
formatDate date =
    Date.format "d MMMM y" date


markdownView : String -> Result String (List (Html msg))
markdownView markdown =
    case Markdown.Parser.parse markdown of
        Ok blocks ->
            Markdown.Renderer.render renderer blocks

        Err errors ->
            Err (List.map Markdown.Parser.deadEndToString errors |> String.join "\n")


renderer : Markdown.Renderer.Renderer (Html msg)
renderer =
    let
        default : Markdown.Renderer.Renderer (Html msg)
        default =
            Markdown.Renderer.defaultHtmlRenderer
    in
    { default
        | heading =
            \{ level, children } ->
                case level of
                    Markdown.Block.H1 ->
                        Html.h2 headingStyle children

                    Markdown.Block.H2 ->
                        Html.h2 headingStyle children

                    Markdown.Block.H3 ->
                        Html.h3 (headingStyle ++ [ Attr.style "font-size" "22px" ]) children

                    Markdown.Block.H4 ->
                        Html.h4 (headingStyle ++ [ Attr.style "font-size" "20px" ]) children

                    Markdown.Block.H5 ->
                        Html.h5 (headingStyle ++ [ Attr.style "font-size" "18px" ]) children

                    Markdown.Block.H6 ->
                        Html.h6 (headingStyle ++ [ Attr.style "font-size" "18px" ]) children
        , paragraph = Html.p [ Attr.style "margin" "0 0 20px" ]
        , blockQuote =
            Html.blockquote
                [ Attr.style "margin" "0 0 20px"
                , Attr.style "padding" "4px 0 4px 20px"
                , Attr.style "border-left" ("3px solid " ++ Style.accent)
                , Attr.style "color" Style.textMuted
                ]
        , unorderedList =
            \items ->
                Html.ul
                    [ Attr.style "margin" "0 0 20px", Attr.style "padding-left" "24px" ]
                    (List.map
                        (\(Markdown.Block.ListItem _ children) -> Html.li [ Attr.style "margin-bottom" "6px" ] children)
                        items
                    )
        , orderedList =
            \startingIndex items ->
                Html.ol
                    [ Attr.start startingIndex, Attr.style "margin" "0 0 20px", Attr.style "padding-left" "24px" ]
                    (List.map (\children -> Html.li [ Attr.style "margin-bottom" "6px" ] children) items)
    }


headingStyle : List (Html.Attribute msg)
headingStyle =
    [ Attr.style "margin" "40px 0 16px"
    , Attr.style "font-family" Style.fontDisplay
    , Attr.style "font-weight" "700"
    , Attr.style "font-size" "26px"
    , Attr.style "line-height" "1.2"
    , Attr.style "letter-spacing" "-0.02em"
    , Attr.style "color" Style.textStrong
    ]
