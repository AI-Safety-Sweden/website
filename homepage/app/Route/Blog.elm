module Route.Blog exposing (ActionData, Data, Model, Msg, RouteParams, route)

import BackendTask exposing (BackendTask)
import BlogPost
import FatalError exposing (FatalError)
import Head
import Head.Seo as Seo
import Html exposing (Html)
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
    {}


type alias Data =
    { posts : List BlogPost.Metadata }


type alias ActionData =
    {}


route : StatelessRoute RouteParams Data ActionData
route =
    RouteBuilder.single
        { head = head
        , data = data
        }
        |> RouteBuilder.buildNoState { view = view }


data : BackendTask FatalError Data
data =
    BlogPost.all |> BackendTask.map (\posts -> { posts = posts })


description : String
description =
    "News and writing from AI Safety Sweden."


head : App Data ActionData RouteParams -> List Head.Tag
head _ =
    Seo.summary
        { canonicalUrlOverride = Nothing
        , siteName = "AI Safety Sweden"
        , image =
            { url = [ "favicon.ico" ] |> UrlPath.join |> Pages.Url.fromPath
            , alt = "AI Safety Sweden"
            , dimensions = Nothing
            , mimeType = Nothing
            }
        , description = description
        , locale = Nothing
        , title = "Blog | AI Safety Sweden"
        }
        |> Seo.website


view : App Data ActionData RouteParams -> Shared.Model -> View (PagesMsg Msg)
view app _ =
    { title = "Blog | AI Safety Sweden"
    , body =
        [ Html.section
            (Style.container
                ++ [ Attr.style "padding-block" "clamp(40px, 9vw, 96px)" ]
            )
            [ Html.div
                [ Attr.attribute "data-scroll-content" ""
                , Attr.style "max-width" "720px"
                , Attr.style "margin" "0 auto"
                ]
                [ Html.h1
                    [ Attr.style "margin" "0"
                    , Attr.style "font-family" Style.fontDisplay
                    , Attr.style "font-weight" "700"
                    , Attr.style "font-size" "clamp(40px, 8vw, 64px)"
                    , Attr.style "line-height" "1"
                    , Attr.style "letter-spacing" "-0.03em"
                    , Attr.style "color" Style.textStrong
                    ]
                    [ Html.text "Blog" ]
                , Html.p
                    [ Attr.style "margin" "20px 0 0"
                    , Attr.style "font-size" "clamp(18px, 3vw, 20px)"
                    , Attr.style "line-height" "1.5"
                    , Attr.style "color" Style.textMuted
                    ]
                    [ Html.text description ]
                , Html.ul
                    [ Attr.style "list-style" "none"
                    , Attr.style "margin" "40px 0 0"
                    , Attr.style "padding" "0"
                    , Attr.style "display" "flex"
                    , Attr.style "flex-direction" "column"
                    , Attr.style "gap" "16px"
                    ]
                    (List.map postCard app.data.posts)
                ]
            ]
        ]
    }


postCard : BlogPost.Metadata -> Html msg
postCard post =
    Html.li []
        [ Html.a
            [ Attr.href ("/blog/" ++ post.slug)
            , Attr.style "display" "block"
            , Attr.style "padding" "24px"
            , Attr.style "background" Style.background
            , Attr.style "border" ("1px solid " ++ Style.border)
            , Attr.style "border-radius" "12px"
            , Attr.style "text-decoration" "none"
            , Attr.style "color" "inherit"
            ]
            [ Html.div
                [ Attr.style "font-size" "15px", Attr.style "color" Style.textFaint ]
                [ Html.text (BlogPost.formatDate post.date) ]
            , Html.h2
                [ Attr.style "margin" "6px 0 0"
                , Attr.style "font-family" Style.fontDisplay
                , Attr.style "font-weight" "700"
                , Attr.style "font-size" "24px"
                , Attr.style "line-height" "1.25"
                , Attr.style "letter-spacing" "-0.01em"
                , Attr.style "color" Style.textStrong
                ]
                [ Html.text post.title ]
            , Html.p
                [ Attr.style "margin" "10px 0 0"
                , Attr.style "font-size" "17px"
                , Attr.style "line-height" "1.5"
                , Attr.style "color" Style.textMuted
                ]
                [ Html.text post.description ]
            ]
        ]
