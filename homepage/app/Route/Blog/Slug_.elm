module Route.Blog.Slug_ exposing (ActionData, Data, Model, Msg, RouteParams, route)

import BackendTask exposing (BackendTask)
import BlogPost exposing (BlogPost)
import FatalError exposing (FatalError)
import Head
import Head.Seo as Seo
import Html
import Html.Attributes as Attr
import Pages.Url
import PagesMsg exposing (PagesMsg)
import RouteBuilder exposing (App, StatelessRoute)
import Shared
import Style
import UrlPath
import View exposing (View)


type alias Model =
    {}


type alias Msg =
    ()


type alias RouteParams =
    { slug : String }


type alias Data =
    { post : BlogPost }


type alias ActionData =
    {}


route : StatelessRoute RouteParams Data ActionData
route =
    RouteBuilder.preRender
        { head = head
        , pages = pages
        , data = data
        }
        |> RouteBuilder.buildNoState { view = view }


pages : BackendTask FatalError (List RouteParams)
pages =
    BlogPost.all |> BackendTask.map (List.map (\post -> { slug = post.slug }))


data : RouteParams -> BackendTask FatalError Data
data routeParams =
    BlogPost.fromSlug routeParams.slug
        |> BackendTask.andThen
            (\post ->
                case BlogPost.markdownView post.body of
                    Ok _ ->
                        BackendTask.succeed { post = post }

                    Err error ->
                        BackendTask.fail (FatalError.fromString ("Couldn't parse the markdown in " ++ routeParams.slug ++ ".md: " ++ error))
            )


head : App Data ActionData RouteParams -> List Head.Tag
head app =
    Seo.summary
        { canonicalUrlOverride = Nothing
        , siteName = "AI Safety Sweden"
        , image =
            { url = [ "favicon.ico" ] |> UrlPath.join |> Pages.Url.fromPath
            , alt = "AI Safety Sweden"
            , dimensions = Nothing
            , mimeType = Nothing
            }
        , description = app.data.post.metadata.description
        , locale = Nothing
        , title = app.data.post.metadata.title ++ " | AI Safety Sweden"
        }
        |> Seo.article
            { tags = []
            , section = Nothing
            , publishedTime = Nothing
            , modifiedTime = Nothing
            , expirationTime = Nothing
            }


view : App Data ActionData RouteParams -> Shared.Model -> View (PagesMsg Msg)
view app _ =
    let
        post : BlogPost
        post =
            app.data.post
    in
    { title = post.metadata.title ++ " | AI Safety Sweden"
    , body =
        [ Html.section
            (Style.container
                ++ [ Attr.style "padding-block" "clamp(40px, 9vw, 96px)" ]
            )
            [ Html.article
                [ Attr.attribute "data-scroll-content" ""
                , Attr.style "max-width" "720px"
                , Attr.style "margin" "0 auto"
                ]
                [ Html.a
                    [ Attr.href "/blog"
                    , Attr.style "display" "inline-block"
                    , Attr.style "padding" "8px 0"
                    , Attr.style "font-size" "16px"
                    , Attr.style "font-weight" "500"
                    ]
                    [ Html.text "← All posts" ]
                , Html.div
                    [ Attr.style "margin-top" "24px", Attr.style "font-size" "16px", Attr.style "color" Style.textFaint ]
                    [ Html.text (BlogPost.formatDate post.metadata.date) ]
                , Html.h1
                    [ Attr.style "margin" "8px 0 0"
                    , Attr.style "font-family" Style.fontDisplay
                    , Attr.style "font-weight" "700"
                    , Attr.style "font-size" "clamp(34px, 6vw, 52px)"
                    , Attr.style "line-height" "1.1"
                    , Attr.style "letter-spacing" "-0.03em"
                    , Attr.style "color" Style.textStrong
                    ]
                    [ Html.text post.metadata.title ]
                , Html.div
                    [ Attr.style "margin-top" "32px"
                    , Attr.style "font-size" "clamp(18px, 2.5vw, 19px)"
                    , Attr.style "line-height" "1.65"
                    , Attr.style "color" Style.textStrong
                    ]
                    (case BlogPost.markdownView post.body of
                        Ok html ->
                            html

                        Err error ->
                            [ Html.text error ]
                    )
                ]
            ]
        ]
    }
