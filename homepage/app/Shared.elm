module Shared exposing
    ( Data
    , Model
    , Msg(..)
    , SharedMsg(..)
    , contactEmail
    , fellowshipUrl
    , joinUrl
    , linkedInUrl
    , lumaCalendarUrl
    , template
    )

import BackendTask exposing (BackendTask)
import Effect exposing (Effect)
import FatalError exposing (FatalError)
import Html exposing (Html)
import Html.Attributes as Attr
import Json.Decode
import Pages.Flags
import Pages.PageUrl exposing (PageUrl)
import Route exposing (Route)
import SharedTemplate exposing (SharedTemplate)
import Style
import Svg
import Svg.Attributes as SvgAttr
import UrlPath exposing (UrlPath)
import View exposing (View)


template : SharedTemplate Msg Model Data msg
template =
    { init = init
    , update = update
    , view = view
    , data = data
    , subscriptions = subscriptions
    , onPageChange = Nothing
    }


type Msg
    = SharedMsg SharedMsg


type alias Data =
    ()


type SharedMsg
    = NoOp


{-| isAutomated is True in browsers driven by scripts (navigator.webdriver), such as crawlers.
-}
type alias Model =
    { isAutomated : Bool }


init :
    Pages.Flags.Flags
    ->
        Maybe
            { path :
                { path : UrlPath
                , query : Maybe String
                , fragment : Maybe String
                }
            , metadata : route
            , pageUrl : Maybe PageUrl
            }
    -> ( Model, Effect Msg )
init flags _ =
    ( { isAutomated =
            case flags of
                Pages.Flags.BrowserFlags json ->
                    Json.Decode.decodeValue (Json.Decode.field "isAutomated" Json.Decode.bool) json
                        |> Result.withDefault False

                Pages.Flags.PreRenderFlags ->
                    False
      }
    , Effect.none
    )


update : Msg -> Model -> ( Model, Effect Msg )
update msg model =
    case msg of
        SharedMsg _ ->
            ( model, Effect.none )


subscriptions : UrlPath -> Model -> Sub Msg
subscriptions _ _ =
    Sub.none


data : BackendTask FatalError Data
data =
    BackendTask.succeed ()


siteName : String
siteName =
    "AI Safety Sweden"


view :
    Data
    ->
        { path : UrlPath
        , route : Maybe Route
        }
    -> Model
    -> (Msg -> msg)
    -> View msg
    -> { body : List (Html msg), title : String }
view _ _ _ _ pageView =
    { body =
        [ Html.div
            [ Attr.id "top"
            , Attr.style "display" "flex"
            , Attr.style "flex-direction" "column"
            , Attr.style "min-height" "100vh"
            ]
            [ header
            , Html.main_
                [ Attr.style "flex-grow" "1"
                , Attr.style "background-color" Style.background
                , Attr.style "background-image" ("radial-gradient(" ++ "#DFDFDF" ++ " 0.5px, transparent 1.5px)")
                , Attr.style "background-size" "24px 24px"
                , Attr.style "background-position" "12px 12px"
                ]
                pageView.body
            , footer
            ]
        ]
    , title = pageView.title
    }


header : Html msg
header =
    Html.header
        [ Attr.style "background" Style.chrome
        , Attr.style "border-bottom" ("1px solid " ++ Style.borderStrong)
        ]
        [ Html.nav
            (Style.container
                ++ [ Attr.attribute "aria-label" "Main"
                   , Attr.style "display" "flex"
                   , Attr.style "flex-wrap" "wrap"
                   , Attr.style "align-items" "center"
                   , Attr.style "justify-content" "space-between"
                   , Attr.style "gap" "12px"
                   , Attr.style "padding-block" "8px"
                   ]
            )
            [ Html.a
                [ Attr.href "/"
                , Attr.attribute "aria-label" siteName
                , Attr.style "display" "flex"
                , Attr.style "align-items" "center"
                , Attr.style "gap" "10px"
                , Attr.style "padding" "10px 0"
                , Attr.style "text-decoration" "none"
                , Attr.style "color" Style.textStrong
                , Attr.style "font-family" Style.fontDisplay
                , Attr.style "font-size" "18px"
                , Attr.style "font-weight" "700"
                , Attr.style "letter-spacing" "-0.01em"
                ]
                [ treeLogo
                , Html.span [ Attr.class "site-title" ] [ Html.text siteName ]
                ]
            , Html.div
                [ Attr.class "nav-links"
                , Attr.style "display" "flex"
                , Attr.style "flex-wrap" "wrap"
                , Attr.style "align-items" "center"
                , Attr.style "gap" "4px 8px"
                , Attr.style "font-size" "16px"
                , Attr.style "font-weight" "500"
                ]
                (List.map
                    (\( href, label ) ->
                        Html.a
                            [ Attr.href href
                            , Attr.class "nav-link"
                            , Attr.style "padding" "12px"
                            , Attr.style "text-decoration" "none"
                            ]
                            [ Html.text label ]
                    )
                    navLinks
                    ++ [ Html.a
                            [ Attr.href joinUrl
                            , Attr.class "join-button"
                            , Attr.style "margin-left" "8px"
                            , Attr.style "padding" "10px 18px"
                            , Attr.style "border-radius" "999px"
                            , Attr.style "background" Style.accent
                            , Attr.style "color" Style.background
                            , Attr.style "font-weight" "600"
                            , Attr.style "text-decoration" "none"
                            ]
                            [ Html.text "Join Discord" ]
                       ]
                )
            ]
        ]


footer : Html msg
footer =
    Html.footer
        [ Attr.style "background" Style.chrome
        , Attr.style "border-top" ("1px solid " ++ Style.borderStrong)
        ]
        [ Html.div
            (Style.container
                ++ [ Attr.style "padding-block" "28px 36px"
                   , Attr.style "display" "flex"
                   , Attr.style "flex-wrap" "wrap"
                   , Attr.style "justify-content" "space-between"
                   , Attr.style "align-items" "center"
                   , Attr.style "gap" "12px"
                   , Attr.style "font-size" "16px"
                   , Attr.style "color" Style.textFaint
                   ]
            )
            [ Html.div
                [ Attr.style "display" "flex"
                , Attr.style "align-items" "center"
                , Attr.style "gap" "12px"
                , Attr.style "font-family" Style.fontDisplay
                , Attr.style "font-weight" "700"
                ]
                [ treeLogo, Html.text siteName ]
            , Html.div
                [ Attr.style "display" "flex"
                , Attr.style "flex-wrap" "wrap"
                , Attr.style "gap" "4px"
                ]
                (List.map
                    (\( href, label ) ->
                        Html.a [ Attr.href href, Attr.style "padding" "12px 4px" ] [ Html.text label ]
                    )
                    externalLinks
                )
            ]
        ]


navLinks : List ( String, String )
navLinks =
    [ ( "/#contact", "Contact" )
    , ( "/#team", "About Us" )
    , ( "/blog", "Blog" )
    ]


externalLinks : List ( String, String )
externalLinks =
    [ ( lumaCalendarUrl, "Luma" )
    , ( fellowshipUrl, "Fellowship" )
    , ( joinUrl, "Discord" )
    , ( linkedInUrl, "LinkedIn" )
    , ( "mailto:" ++ contactEmail, contactEmail )
    ]


linkedInUrl : String
linkedInUrl =
    "https://www.linkedin.com/company/88036557/"


contactEmail : String
contactEmail =
    "info@aisafetysweden.se"


fellowshipUrl : String
fellowshipUrl =
    "https://forms.gle/TZ3iCVVqhTqLkmGX9"


lumaCalendarUrl : String
lumaCalendarUrl =
    "https://luma.com/aisafetysweden"


{-| The signup form. Links to Discord go here first, and the form's thanks page links on to Discord.
-}
joinUrl : String
joinUrl =
    "/join"


treeLogo : Html msg
treeLogo =
    let
        branch : Float -> Float -> Float -> Float -> Svg.Svg msg
        branch x1 y1 x2 y2 =
            Svg.line
                [ SvgAttr.x1 (String.fromFloat x1)
                , SvgAttr.y1 (String.fromFloat y1)
                , SvgAttr.x2 (String.fromFloat x2)
                , SvgAttr.y2 (String.fromFloat y2)
                ]
                []

        node : Float -> Float -> Svg.Svg msg
        node cx cy =
            Svg.circle
                [ SvgAttr.cx (String.fromFloat cx)
                , SvgAttr.cy (String.fromFloat cy)
                , SvgAttr.r "2.5"
                ]
                []
    in
    Svg.svg
        [ SvgAttr.width "36"
        , SvgAttr.height "36"
        , SvgAttr.viewBox "-1 0 50 50"
        , SvgAttr.stroke Style.accent
        , Attr.attribute "aria-hidden" "true"
        ]
        [ Svg.g
            [ SvgAttr.fill "none"
            , SvgAttr.strokeWidth "2.6"
            , SvgAttr.strokeLinecap "round"
            ]
            [ branch 24 8.6 24 48
            , branch 24 16 16 21.6
            , branch 24 16 32 21.6
            , branch 24 25 12 33.4
            , branch 24 25 36 33.4
            , branch 24 34 8 45.2
            , branch 24 34 40 45.2
            ]
        , Svg.g
            [ SvgAttr.fill Style.chrome
            , SvgAttr.strokeWidth "2.3"
            ]
            [ node 24 6
            , node 16 21.6
            , node 32 21.6
            , node 12 33.4
            , node 36 33.4
            , node 8 45.2
            , node 40 45.2
            ]
        ]
