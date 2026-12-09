module BlogStats exposing (view)

{-| The admin page's blog section: how often each blog page is opened, how long it stays on screen
and how far down people scroll.
-}

import BlogView exposing (BlogView)
import Dict exposing (Dict)
import Html exposing (Html)
import Html.Attributes as Attr
import Style
import Time


type alias PageStats =
    { path : String
    , views : List BlogView
    }


view : Time.Posix -> List BlogView -> List (Html msg)
view time blogViews =
    if List.isEmpty blogViews then
        [ Html.p [ Attr.style "margin-top" "0", Attr.style "color" Style.textMuted ]
            [ Html.text "Nobody has opened the blog since this started being tracked." ]
        ]

    else
        [ Html.p [ Attr.style "margin-top" "0", Attr.style "color" Style.textMuted ]
            [ Html.text
                (String.fromInt (List.length blogViews)
                    ++ " visits to the blog, by page. Time counts only while the page is on screen. Scroll is how far down the post's text the reader got, where 100% means they saw the end. Medians are used since a few tabs left open would throw off an average."
                )
            ]
        , Html.div [ Attr.style "overflow-x" "auto" ]
            [ Html.table
                [ Attr.style "border-collapse" "collapse"
                , Attr.style "width" "100%"
                , Attr.style "min-width" "760px"
                , Attr.style "font-size" "15px"
                , Attr.style "font-variant-numeric" "tabular-nums"
                ]
                [ Html.thead []
                    [ Html.tr []
                        (List.indexedMap
                            (\index title ->
                                Html.th
                                    [ Attr.style "text-align"
                                        (if index == 0 then
                                            "left"

                                         else
                                            "right"
                                        )
                                    , Attr.style "vertical-align" "bottom"
                                    , Attr.style "padding" "8px 6px"
                                    , Attr.style "border-bottom" ("1px solid " ++ Style.borderStrong)
                                    ]
                                    [ Html.text title ]
                            )
                            [ "Page", "Views", "Last 30 days", "Median time", "Median scroll", "Scrolled 25%", "50%", "75%", "To the end" ]
                        )
                    ]
                , Html.tbody [] (List.map (pageRow time) (byPage blogViews))
                ]
            ]
        ]


{-| The blog index first, then posts with the most views.
-}
byPage : List BlogView -> List PageStats
byPage blogViews =
    let
        grouped : Dict String (List BlogView)
        grouped =
            List.foldl
                (\blogView dict -> Dict.update blogView.path (\views -> Just (blogView :: Maybe.withDefault [] views)) dict)
                Dict.empty
                blogViews
    in
    Dict.toList grouped
        |> List.map (\( path, views ) -> { path = path, views = views })
        |> List.sortBy
            (\page ->
                if page.path == "/blog" then
                    ( 0, 0 )

                else
                    ( 1, negate (List.length page.views) )
            )


pageRow : Time.Posix -> PageStats -> Html msg
pageRow time page =
    let
        total : Int
        total =
            List.length page.views

        lastMonth : Int
        lastMonth =
            List.filter
                (\blogView -> Time.posixToMillis time - Time.posixToMillis blogView.openedAt < 30 * 24 * 60 * 60 * 1000)
                page.views
                |> List.length

        scrolledAtLeast : Int -> String
        scrolledAtLeast percent =
            percentOf total (List.filter (\blogView -> blogView.scrollPercent >= percent) page.views |> List.length)
    in
    Html.tr []
        (Html.td [ Attr.style "padding" "8px 6px", Attr.style "border-bottom" ("1px solid " ++ Style.border), Attr.style "overflow-wrap" "anywhere" ]
            [ Html.a [ Attr.href ("https://aisafetysweden.se" ++ page.path), Attr.target "_blank", Attr.style "color" Style.accent ]
                [ Html.text
                    (if page.path == "/blog" then
                        "Blog (list of posts)"

                     else
                        String.dropLeft 6 page.path
                    )
                ]
            ]
            :: List.map
                (\text ->
                    Html.td
                        [ Attr.style "padding" "8px 6px"
                        , Attr.style "border-bottom" ("1px solid " ++ Style.border)
                        , Attr.style "text-align" "right"
                        , Attr.style "white-space" "nowrap"
                        ]
                        [ Html.text text ]
                )
                [ String.fromInt total
                , String.fromInt lastMonth
                , formatDuration (median (List.map .seconds page.views))
                , String.fromInt (median (List.map .scrollPercent page.views)) ++ "%"
                , scrolledAtLeast 25
                , scrolledAtLeast 50
                , scrolledAtLeast 75
                , scrolledAtLeast 100
                ]
        )


percentOf : Int -> Int -> String
percentOf total count =
    if total == 0 then
        "0%"

    else
        String.fromInt (round (100 * toFloat count / toFloat total)) ++ "%"


median : List Int -> Int
median values =
    let
        sorted : List Int
        sorted =
            List.sort values

        count : Int
        count =
            List.length sorted
    in
    case List.drop ((count - 1) // 2) sorted of
        first :: second :: _ ->
            if modBy 2 count == 0 then
                round (toFloat (first + second) / 2)

            else
                first

        [ first ] ->
            first

        [] ->
            0


formatDuration : Int -> String
formatDuration seconds =
    if seconds < 60 then
        String.fromInt seconds ++ "s"

    else
        String.fromInt (seconds // 60) ++ "m " ++ String.fromInt (modBy 60 seconds) ++ "s"
