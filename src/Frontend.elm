module Frontend exposing (app, app_)

import Browser exposing (UrlRequest(..))
import Browser.Navigation
import Dict exposing (Dict)
import Effect.Browser
import Effect.Browser.Dom as Dom
import Effect.Browser.Events
import Effect.Browser.Navigation as Navigation exposing (Key)
import Effect.Command as Command exposing (Command, FrontendOnly)
import Effect.File.Download
import Effect.Lamdera as Lamdera
import Effect.Subscription as Subscription
import Effect.Task as Task
import Effect.Time as Time
import FormProgress exposing (FormProgress)
import Html exposing (Html)
import Html.Attributes as Attr
import Html.Events
import Id exposing (Id, SubmissionId)
import Json.Encode
import Lamdera as LamderaCore
import LoginForm
import PageViewStats
import SeqDict
import Style
import Submission exposing (Submission)
import Types exposing (AdminData, FrontendModel, FrontendMsg(..), LoggedInModel, Page(..), ToBackend(..), ToFrontend(..))
import Url exposing (Url)
import UserTable


app :
    { init : Url -> Browser.Navigation.Key -> ( FrontendModel, Cmd FrontendMsg )
    , view : FrontendModel -> Effect.Browser.Document FrontendMsg
    , update : FrontendMsg -> FrontendModel -> ( FrontendModel, Cmd FrontendMsg )
    , updateFromBackend : ToFrontend -> FrontendModel -> ( FrontendModel, Cmd FrontendMsg )
    , subscriptions : FrontendModel -> Sub FrontendMsg
    , onUrlRequest : UrlRequest -> FrontendMsg
    , onUrlChange : Url -> FrontendMsg
    }
app =
    Lamdera.frontend LamderaCore.sendToBackend app_


app_ :
    { init : Url -> Key -> ( FrontendModel, Command FrontendOnly ToBackend FrontendMsg )
    , onUrlRequest : UrlRequest -> FrontendMsg
    , onUrlChange : Url -> FrontendMsg
    , update : FrontendMsg -> FrontendModel -> ( FrontendModel, Command FrontendOnly ToBackend FrontendMsg )
    , updateFromBackend : ToFrontend -> FrontendModel -> ( FrontendModel, Command FrontendOnly ToBackend FrontendMsg )
    , subscriptions : FrontendModel -> Subscription.Subscription FrontendOnly FrontendMsg
    , view : FrontendModel -> Effect.Browser.Document FrontendMsg
    }
app_ =
    { init = init
    , onUrlRequest = UrlClicked
    , onUrlChange = UrlChanged
    , update = update
    , updateFromBackend = updateFromBackend
    , subscriptions = \_ -> Effect.Browser.Events.onResize (\width _ -> GotWindowWidth width)
    , view = view
    }


init : Url -> Key -> ( FrontendModel, Command FrontendOnly ToBackend FrontendMsg )
init _ key =
    ( { key = key, zone = Time.utc, time = Time.millisToPosix 0, page = CheckingLogin, windowWidth = 1100 }
    , Command.batch
        [ Lamdera.sendToBackend CheckLoginRequest
        , Task.perform (\viewport -> GotWindowWidth (round viewport.viewport.width)) Dom.getViewport
        , Task.perform GotZone Time.here
        , Task.perform GotTime Time.now
        ]
    )


update : FrontendMsg -> FrontendModel -> ( FrontendModel, Command FrontendOnly ToBackend FrontendMsg )
update msg model =
    case msg of
        UrlClicked urlRequest ->
            case urlRequest of
                Internal url ->
                    ( model, Navigation.pushUrl model.key (Url.toString url) )

                External url ->
                    ( model, Navigation.load url )

        UrlChanged _ ->
            ( model, Command.none )

        GotZone zone ->
            ( { model | zone = zone }, Command.none )

        GotTime time ->
            ( { model | time = time }, Command.none )

        GotWindowWidth width ->
            ( { model | windowWidth = width }, Command.none )

        LoginFormMsg loginFormMsg ->
            case model.page of
                NotLoggedIn loginForm ->
                    let
                        ( loginForm2, cmd ) =
                            LoginForm.update
                                (\email -> Lamdera.sendToBackend (GetLoginCodeRequest email))
                                (\code -> Lamdera.sendToBackend (LoginWithCodeRequest code))
                                loginFormMsg
                                loginForm
                    in
                    ( { model | page = NotLoggedIn loginForm2 }, Command.map identity LoginFormMsg cmd )

                CheckingLogin ->
                    ( model, Command.none )

                LoggedIn _ ->
                    ( model, Command.none )

        PressedLogOut ->
            ( model, Lamdera.sendToBackend LogOutRequest )

        UserTableMsg userTableMsg ->
            updateLoggedIn
                (\loggedIn ->
                    let
                        ( userTable, cmd ) =
                            UserTable.update loggedIn.users userTableMsg loggedIn.userTable
                    in
                    ( { loggedIn | userTable = userTable, userTableError = Nothing }, Command.map identity UserTableMsg cmd )
                )
                model

        PressedSaveUserChanges ->
            updateLoggedIn
                (\loggedIn ->
                    let
                        userTable =
                            UserTable.applyEditingCell loggedIn.users loggedIn.userTable

                        changes : UserTable.UserChanges
                        changes =
                            { changedUsers = userTable.changedUsers
                            , newUsers = userTable.newUsers
                            , deletedUsers = userTable.deletedUsers
                            }
                    in
                    case UserTable.applyChanges model.time loggedIn.userId changes loggedIn.users of
                        Ok _ ->
                            ( { loggedIn | userTable = UserTable.init, userTableError = Nothing }
                            , Lamdera.sendToBackend (ChangeUsersRequest changes)
                            )

                        Err error ->
                            ( { loggedIn | userTable = userTable, userTableError = Just error }, Command.none )
                )
                model

        PressedExportSignups ->
            case model.page of
                LoggedIn loggedIn ->
                    ( model
                    , SeqDict.values loggedIn.submissions
                        |> List.sortBy (\submission -> Time.posixToMillis submission.submittedAt)
                        |> Json.Encode.list Submission.encodeReadable
                        |> Json.Encode.encode 2
                        |> Effect.File.Download.string ("signups-" ++ Style.date model.zone model.time ++ ".json") "application/json"
                    )

                CheckingLogin ->
                    ( model, Command.none )

                NotLoggedIn _ ->
                    ( model, Command.none )

        ToggledNotifyOnSignup enabled ->
            updateLoggedIn
                (\loggedIn -> ( { loggedIn | notifyOnSignup = enabled }, Lamdera.sendToBackend (SetNotifyOnSignupRequest enabled) ))
                model

        PressedSubmission submissionId ->
            updateLoggedIn
                (\loggedIn ->
                    ( { loggedIn
                        | expandedSubmission =
                            if loggedIn.expandedSubmission == Just submissionId then
                                Nothing

                            else
                                Just submissionId
                        , confirmDeleteSubmission = Nothing
                      }
                    , Command.none
                    )
                )
                model

        HoveredChartDay day ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | hoveredChartDay = Just day }, Command.none )) model

        UnhoveredChart ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | hoveredChartDay = Nothing }, Command.none )) model

        HoveredProgressBar answered ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | hoveredProgressBar = Just answered }, Command.none )) model

        UnhoveredProgressChart ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | hoveredProgressBar = Nothing }, Command.none )) model

        PressedSignupsPage page ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | signupsPage = page }, Command.none )) model

        PressedDeleteSubmission submissionId ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | confirmDeleteSubmission = Just submissionId }, Command.none )) model

        PressedConfirmDeleteSubmission submissionId ->
            updateLoggedIn
                (\loggedIn ->
                    ( { loggedIn | confirmDeleteSubmission = Nothing }
                    , Lamdera.sendToBackend (DeleteSubmissionRequest submissionId)
                    )
                )
                model

        PressedCancelDeleteSubmission ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | confirmDeleteSubmission = Nothing }, Command.none )) model


updateLoggedIn :
    (LoggedInModel -> ( LoggedInModel, Command FrontendOnly ToBackend FrontendMsg ))
    -> FrontendModel
    -> ( FrontendModel, Command FrontendOnly ToBackend FrontendMsg )
updateLoggedIn func model =
    case model.page of
        LoggedIn loggedIn ->
            let
                ( loggedIn2, cmd ) =
                    func loggedIn
            in
            ( { model | page = LoggedIn loggedIn2 }, cmd )

        CheckingLogin ->
            ( model, Command.none )

        NotLoggedIn _ ->
            ( model, Command.none )


updateLoginForm : (LoginForm.LoginForm -> LoginForm.LoginForm) -> FrontendModel -> FrontendModel
updateLoginForm func model =
    case model.page of
        NotLoggedIn loginForm ->
            { model | page = NotLoggedIn (func loginForm) }

        CheckingLogin ->
            model

        LoggedIn _ ->
            model


loggedInPage : AdminData -> Page
loggedInPage data =
    LoggedIn
        { userId = data.userId
        , users = data.users
        , submissions = data.submissions
        , userTable = UserTable.init
        , userTableError = Nothing
        , notifyOnSignup = data.notifyOnSignup
        , expandedSubmission = Nothing
        , confirmDeleteSubmission = Nothing
        , hoveredChartDay = Nothing
        , formProgress = data.formProgress
        , hoveredProgressBar = Nothing
        , signupsPage = 0
        , pageViews = data.pageViews
        }


updateFromBackend : ToFrontend -> FrontendModel -> ( FrontendModel, Command FrontendOnly ToBackend FrontendMsg )
updateFromBackend msg model =
    case msg of
        CheckLoginResponse (Ok data) ->
            ( { model | page = loggedInPage data }, Command.none )

        CheckLoginResponse (Err ()) ->
            ( { model | page = NotLoggedIn LoginForm.initWithEmail }, Command.none )

        GetLoginCodeRateLimited ->
            ( updateLoginForm LoginForm.rateLimited model, Command.none )

        EmailNotAllowedResponse ->
            ( updateLoginForm LoginForm.emailNotAllowed model, Command.none )

        LoginWithCodeResponse (Ok data) ->
            ( { model | page = loggedInPage data }, Command.none )

        LoginWithCodeResponse (Err code) ->
            ( updateLoginForm (LoginForm.invalidCode code) model, Command.none )

        LoggedOutResponse ->
            ( { model | page = CheckingLogin }, Lamdera.sendToBackend CheckLoginRequest )

        UsersChanged users ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | users = users }, Command.none )) model

        ChangeUsersRejected error ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | userTableError = Just error }, Command.none )) model

        SubmissionAdded submissionId submission ->
            updateLoggedIn
                (\loggedIn -> ( { loggedIn | submissions = SeqDict.insert submissionId submission loggedIn.submissions }, Command.none ))
                model

        NotifyOnSignupChanged enabled ->
            updateLoggedIn (\loggedIn -> ( { loggedIn | notifyOnSignup = enabled }, Command.none )) model

        SubmissionDeleted submissionId ->
            updateLoggedIn
                (\loggedIn -> ( { loggedIn | submissions = SeqDict.remove submissionId loggedIn.submissions }, Command.none ))
                model


view : FrontendModel -> Effect.Browser.Document FrontendMsg
view model =
    { title = "AI Safety Sweden admin"
    , body =
        [ Html.div
            [ Attr.style "font-family" "'IBM Plex Sans', system-ui, sans-serif"
            , Attr.style "color" Style.textStrong
            , Attr.style "background" Style.background
            , Attr.style "min-height" "100vh"
            , Attr.style "line-height" "1.5"
            ]
            [ case model.page of
                CheckingLogin ->
                    Html.p [ Attr.style "padding" "40px", Attr.style "color" Style.textFaint ] [ Html.text "Loading…" ]

                NotLoggedIn loginForm ->
                    LoginForm.view loginForm |> Html.map LoginFormMsg

                LoggedIn loggedIn ->
                    loggedInView model.zone model.time model.windowWidth loggedIn
            ]
        ]
    }


loggedInView : Time.Zone -> Time.Posix -> Int -> LoggedInModel -> Html FrontendMsg
loggedInView zone time windowWidth model =
    Html.div
        [ Attr.style "max-width" "1100px"
        , Attr.style "margin" "0 auto"
        , Attr.style "padding" "24px 20px 80px"
        ]
        [ Html.div
            [ Attr.style "display" "flex"
            , Attr.style "justify-content" "space-between"
            , Attr.style "align-items" "center"
            , Attr.style "gap" "16px"
            ]
            [ Html.h1 [ Attr.style "margin" "0", Attr.style "font-size" "26px" ] [ Html.text "AI Safety Sweden admin" ]
            , Html.div [ Attr.style "display" "flex", Attr.style "align-items" "center", Attr.style "gap" "12px" ]
                [ case SeqDict.get model.userId model.users of
                    Just user ->
                        Html.span [ Attr.style "color" Style.textFaint ] [ Html.text user.name ]

                    Nothing ->
                        Html.text ""
                , Style.smallButton PressedLogOut "Log out"
                ]
            ]
        , section ("Signups (" ++ String.fromInt (SeqDict.size model.submissions) ++ ")")
            [ Html.div
                [ Attr.style "display" "flex"
                , Attr.style "flex-wrap" "wrap"
                , Attr.style "align-items" "center"
                , Attr.style "gap" "12px 24px"
                , Attr.style "margin-bottom" "12px"
                ]
                [ Html.label
                    [ Attr.style "display" "flex", Attr.style "align-items" "center", Attr.style "gap" "8px", Attr.style "cursor" "pointer" ]
                    [ Html.input
                        [ Attr.type_ "checkbox"
                        , Attr.checked model.notifyOnSignup
                        , Html.Events.onCheck ToggledNotifyOnSignup
                        , Attr.style "width" "18px"
                        , Attr.style "height" "18px"
                        , Attr.style "accent-color" Style.accent
                        ]
                        []
                    , Html.text "Email me about new signups (at most one email an hour)"
                    ]
                , if SeqDict.isEmpty model.submissions then
                    Html.text ""

                  else
                    Style.smallButton PressedExportSignups "Export as JSON"
                ]
            , signupsPerDayChart zone time model
            , submissionsView zone windowWidth model
            ]
        , section "Signup form progress" (formProgressView model)
        , section "Page views" (PageViewStats.view time model.pageViews)
        , section "Users"
            [ Html.p [ Attr.style "margin-top" "0", Attr.style "color" Style.textMuted ]
                [ Html.text "Only these people can log in. Click a cell to edit it." ]
            , UserTable.view zone model.users model.userTable |> Html.map UserTableMsg
            , Html.div
                [ Attr.style "display" "flex"
                , Attr.style "flex-wrap" "wrap"
                , Attr.style "align-items" "center"
                , Attr.style "gap" "12px"
                , Attr.style "margin-top" "16px"
                ]
                (Style.smallButton (UserTableMsg UserTable.PressedAddUserRow) "Add user"
                    :: (if UserTable.hasChanges model.userTable then
                            [ Style.smallButton (UserTableMsg UserTable.PressedResetUserChanges) "Reset"
                            , Style.button PressedSaveUserChanges "Save changes"
                            ]

                        else
                            []
                       )
                    ++ [ case model.userTableError of
                            Just error ->
                                Html.span [ Attr.style "color" Style.error ] [ Html.text (UserTable.errorText error) ]

                            Nothing ->
                                Html.text ""
                       ]
                )
            ]
        ]


section : String -> List (Html msg) -> Html msg
section title content =
    Html.section [ Attr.style "margin-top" "40px" ]
        (Html.h2
            [ Attr.style "font-size" "18px"
            , Attr.style "letter-spacing" "0.08em"
            , Attr.style "text-transform" "uppercase"
            , Attr.style "color" Style.accent
            , Attr.style "padding-bottom" "8px"
            , Attr.style "border-bottom" ("1px solid " ++ Style.border)
            ]
            [ Html.text title ]
            :: content
        )


signupsPerDayChart : Time.Zone -> Time.Posix -> LoggedInModel -> Html FrontendMsg
signupsPerDayChart zone time model =
    let
        submittedTimes : List Time.Posix
        submittedTimes =
            SeqDict.values model.submissions |> List.map .submittedAt

        counts : Dict String Int
        counts =
            List.foldl
                (\submittedAt dict ->
                    Dict.update
                        (Style.date zone submittedAt)
                        (\count -> Just (Maybe.withDefault 0 count + 1))
                        dict
                )
                Dict.empty
                submittedTimes
    in
    case List.minimum (List.map Time.posixToMillis submittedTimes) of
        Just firstMillis ->
            let
                days : List String
                days =
                    daysBetween zone (Time.millisToPosix firstMillis) (Time.millisToPosix (max firstMillis (Time.posixToMillis time)))

                maxCount : Int
                maxCount =
                    Dict.values counts |> List.maximum |> Maybe.withDefault 1

                axisLabel : String -> Html msg
                axisLabel text =
                    Html.span [ Attr.style "font-size" "13px", Attr.style "color" Style.textFaint ] [ Html.text text ]
            in
            Html.div [ Attr.style "margin-bottom" "24px" ]
                [ Html.div
                    [ Attr.style "font-size" "14px", Attr.style "color" Style.textMuted, Attr.style "margin-bottom" "8px" ]
                    [ Html.text "Signups per day" ]
                , Html.div [ Attr.style "display" "flex", Attr.style "gap" "8px" ]
                    [ Html.div
                        [ Attr.style "display" "flex"
                        , Attr.style "flex-direction" "column"
                        , Attr.style "justify-content" "space-between"
                        , Attr.style "align-items" "flex-end"
                        , Attr.style "height" "120px"
                        , Attr.style "margin-top" "-7px"
                        , Attr.style "margin-bottom" "-7px"
                        ]
                        [ axisLabel (String.fromInt maxCount), axisLabel "0" ]
                    , Html.div [ Attr.style "flex" "1", Attr.style "min-width" "0" ]
                        [ Html.div
                            [ Attr.style "display" "flex"
                            , Attr.style "align-items" "flex-end"
                            , Attr.style "gap" "2px"
                            , Attr.style "height" "120px"
                            , Attr.style "border-bottom" ("1px solid " ++ Style.borderStrong)
                            , Attr.style "background"
                                ("linear-gradient(" ++ Style.border ++ ", " ++ Style.border ++ ") top / 100% 1px no-repeat")
                            , Html.Events.onMouseLeave UnhoveredChart
                            ]
                            (List.indexedMap
                                (\index day ->
                                    let
                                        count : Int
                                        count =
                                            Dict.get day counts |> Maybe.withDefault 0

                                        isHovered : Bool
                                        isHovered =
                                            model.hoveredChartDay == Just day
                                    in
                                    Html.div
                                        [ Html.Events.onMouseEnter (HoveredChartDay day)
                                        , Html.Events.onClick (HoveredChartDay day)
                                        , Attr.style "position" "relative"
                                        , Attr.style "flex" "1"
                                        , Attr.style "height" "100%"
                                        , Attr.style "display" "flex"
                                        , Attr.style "align-items" "flex-end"
                                        ]
                                        (Html.div
                                            [ Attr.style "width" "100%"
                                            , Attr.style "height" (String.fromFloat (100 * toFloat count / toFloat maxCount) ++ "%")
                                            , Attr.style "background"
                                                (if isHovered then
                                                    Style.textStrong

                                                 else
                                                    Style.accent
                                                )
                                            , Attr.style "border-radius" "4px 4px 0 0"
                                            ]
                                            []
                                            :: (if isHovered then
                                                    [ Html.div
                                                        [ Attr.style "position" "absolute"
                                                        , Attr.style "bottom" "calc(100% + 6px)"
                                                        , if index * 3 < List.length days then
                                                            Attr.style "left" "0"

                                                          else if index * 3 < List.length days * 2 then
                                                            Attr.style "left" "50%"

                                                          else
                                                            Attr.style "right" "0"
                                                        , if index * 3 < List.length days || index * 3 >= List.length days * 2 then
                                                            Attr.style "transform" "none"

                                                          else
                                                            Attr.style "transform" "translateX(-50%)"
                                                        , Attr.style "padding" "4px 8px"
                                                        , Attr.style "border-radius" "6px"
                                                        , Attr.style "background" Style.textStrong
                                                        , Attr.style "color" Style.background
                                                        , Attr.style "font-size" "13px"
                                                        , Attr.style "white-space" "nowrap"
                                                        , Attr.style "pointer-events" "none"
                                                        , Attr.style "z-index" "1"
                                                        ]
                                                        [ Html.text
                                                            (day
                                                                ++ ": "
                                                                ++ String.fromInt count
                                                                ++ (if count == 1 then
                                                                        " signup"

                                                                    else
                                                                        " signups"
                                                                   )
                                                            )
                                                        ]
                                                    ]

                                                else
                                                    []
                                               )
                                        )
                                )
                                days
                            )
                        , Html.div
                            [ Attr.style "display" "flex", Attr.style "justify-content" "space-between", Attr.style "margin-top" "4px" ]
                            [ axisLabel (List.head days |> Maybe.withDefault "")
                            , axisLabel (List.reverse days |> List.head |> Maybe.withDefault "")
                            ]
                        ]
                    ]
                ]

        Nothing ->
            Html.text ""


formProgressView : LoggedInModel -> List (Html FrontendMsg)
formProgressView model =
    let
        total : Int
        total =
            List.length model.formProgress

        notFinished : List FormProgress
        notFinished =
            List.filter (\visit -> not visit.finished) model.formProgress

        onlyOpened : Int
        onlyOpened =
            List.filter (\visit -> visit.answered == 0) notFinished |> List.length

        finished : Int
        finished =
            total - List.length notFinished
    in
    if total == 0 then
        [ Html.p [ Attr.style "margin-top" "0", Attr.style "color" Style.textMuted ]
            [ Html.text "Nobody has opened the signup form since this started being tracked." ]
        ]

    else
        [ Html.p [ Attr.style "margin-top" "0", Attr.style "color" Style.textMuted ]
            [ Html.text
                ("How far each of the "
                    ++ String.fromInt total
                    ++ " visits to the signup form got. Only the number of answered questions is recorded, never the answers. Visits from people still filling in the form count as not finished."
                )
            ]
        , Html.div
            [ Attr.style "display" "grid"
            , Attr.style "grid-template-columns" "auto 1fr auto"
            , Attr.style "align-items" "center"
            , Attr.style "gap" "8px 12px"
            , Attr.style "margin-bottom" "24px"
            ]
            (List.concatMap
                (\( label, count ) ->
                    [ Html.span [ Attr.style "font-size" "14px", Attr.style "color" Style.textMuted ] [ Html.text label ]
                    , Html.div [ Attr.style "height" "20px", Attr.style "background" Style.surface, Attr.style "border-radius" "0 4px 4px 0" ]
                        [ Html.div
                            [ Attr.style "height" "100%"
                            , Attr.style "width" (String.fromFloat (100 * toFloat count / toFloat total) ++ "%")
                            , Attr.style "background" Style.accent
                            , Attr.style "border-radius" "0 4px 4px 0"
                            ]
                            []
                        ]
                    , Html.span [ Attr.style "font-size" "14px", Attr.style "font-variant-numeric" "tabular-nums" ]
                        [ Html.text (String.fromInt count ++ " (" ++ String.fromInt (round (100 * toFloat count / toFloat total)) ++ "%)") ]
                    ]
                )
                [ ( "Only opened it", onlyOpened )
                , ( "Answered some questions", List.length notFinished - onlyOpened )
                , ( "Signed up", finished )
                ]
            )
        , answeredBeforeLeavingChart model.hoveredProgressBar notFinished
        ]


{-| For the visits that didn't sign up, how many questions they answered before leaving.
-}
answeredBeforeLeavingChart : Maybe Int -> List FormProgress -> Html FrontendMsg
answeredBeforeLeavingChart hovered notFinished =
    let
        counts : Dict Int Int
        counts =
            List.foldl
                (\visit dict -> Dict.update visit.answered (\count -> Just (Maybe.withDefault 0 count + 1)) dict)
                Dict.empty
                notFinished

        mostAnswered : Int
        mostAnswered =
            Dict.keys counts |> List.maximum |> Maybe.withDefault 0

        maxCount : Int
        maxCount =
            Dict.values counts |> List.maximum |> Maybe.withDefault 1

        bars : List Int
        bars =
            List.range 0 mostAnswered

        axisLabel : String -> Html msg
        axisLabel text =
            Html.span [ Attr.style "font-size" "13px", Attr.style "color" Style.textFaint ] [ Html.text text ]
    in
    if List.isEmpty notFinished then
        Html.text ""

    else
        Html.div []
            [ Html.div
                [ Attr.style "font-size" "14px", Attr.style "color" Style.textMuted, Attr.style "margin-bottom" "8px" ]
                [ Html.text "Questions answered by visits that didn't sign up" ]
            , Html.div [ Attr.style "display" "flex", Attr.style "gap" "8px" ]
                [ Html.div
                    [ Attr.style "display" "flex"
                    , Attr.style "flex-direction" "column"
                    , Attr.style "justify-content" "space-between"
                    , Attr.style "align-items" "flex-end"
                    , Attr.style "height" "120px"
                    , Attr.style "margin-top" "-7px"
                    , Attr.style "margin-bottom" "-7px"
                    ]
                    [ axisLabel (String.fromInt maxCount), axisLabel "0" ]
                , Html.div [ Attr.style "flex" "1", Attr.style "min-width" "0" ]
                    [ Html.div
                        [ Attr.style "display" "flex"
                        , Attr.style "align-items" "flex-end"
                        , Attr.style "gap" "2px"
                        , Attr.style "height" "120px"
                        , Attr.style "border-bottom" ("1px solid " ++ Style.borderStrong)
                        , Attr.style "background"
                            ("linear-gradient(" ++ Style.border ++ ", " ++ Style.border ++ ") top / 100% 1px no-repeat")
                        , Html.Events.onMouseLeave UnhoveredProgressChart
                        ]
                        (List.map
                            (\answered ->
                                let
                                    count : Int
                                    count =
                                        Dict.get answered counts |> Maybe.withDefault 0

                                    isHovered : Bool
                                    isHovered =
                                        hovered == Just answered
                                in
                                Html.div
                                    [ Html.Events.onMouseEnter (HoveredProgressBar answered)
                                    , Html.Events.onClick (HoveredProgressBar answered)
                                    , Attr.style "position" "relative"
                                    , Attr.style "flex" "1"
                                    , Attr.style "height" "100%"
                                    , Attr.style "display" "flex"
                                    , Attr.style "align-items" "flex-end"
                                    ]
                                    (Html.div
                                        [ Attr.style "width" "100%"
                                        , Attr.style "height" (String.fromFloat (100 * toFloat count / toFloat maxCount) ++ "%")
                                        , Attr.style "background"
                                            (if isHovered then
                                                Style.textStrong

                                             else
                                                Style.accent
                                            )
                                        , Attr.style "border-radius" "4px 4px 0 0"
                                        ]
                                        []
                                        :: (if isHovered then
                                                [ Html.div
                                                    [ Attr.style "position" "absolute"
                                                    , Attr.style "bottom" "calc(100% + 6px)"
                                                    , if answered * 3 < List.length bars then
                                                        Attr.style "left" "0"

                                                      else if answered * 3 < List.length bars * 2 then
                                                        Attr.style "left" "50%"

                                                      else
                                                        Attr.style "right" "0"
                                                    , if answered * 3 < List.length bars || answered * 3 >= List.length bars * 2 then
                                                        Attr.style "transform" "none"

                                                      else
                                                        Attr.style "transform" "translateX(-50%)"
                                                    , Attr.style "padding" "4px 8px"
                                                    , Attr.style "border-radius" "6px"
                                                    , Attr.style "background" Style.textStrong
                                                    , Attr.style "color" Style.background
                                                    , Attr.style "font-size" "13px"
                                                    , Attr.style "white-space" "nowrap"
                                                    , Attr.style "pointer-events" "none"
                                                    , Attr.style "z-index" "1"
                                                    ]
                                                    [ Html.text
                                                        (String.fromInt count
                                                            ++ (if count == 1 then
                                                                    " visit answered "

                                                                else
                                                                    " visits answered "
                                                               )
                                                            ++ String.fromInt answered
                                                            ++ (if answered == 1 then
                                                                    " question"

                                                                else
                                                                    " questions"
                                                               )
                                                        )
                                                    ]
                                                ]

                                            else
                                                []
                                           )
                                    )
                            )
                            bars
                        )
                    , Html.div
                        [ Attr.style "display" "flex", Attr.style "justify-content" "space-between", Attr.style "margin-top" "4px" ]
                        [ axisLabel "0 answered", axisLabel (String.fromInt mostAnswered ++ " answered") ]
                    ]
                ]
            ]


{-| Every local date from the first time to the last, as Style.date strings. Steps from noon so that
a daylight saving change can't skip or repeat a day.
-}
daysBetween : Time.Zone -> Time.Posix -> Time.Posix -> List String
daysBetween zone first last =
    let
        noonMillis : Int
        noonMillis =
            Time.posixToMillis first
                - (((Time.toHour zone first * 60 + Time.toMinute zone first) * 60 + Time.toSecond zone first) * 1000)
                + (12 * 60 * 60 * 1000)

        lastDay : String
        lastDay =
            Style.date zone last

        step : Int -> List String -> List String
        step millis days =
            let
                day : String
                day =
                    Style.date zone (Time.millisToPosix millis)
            in
            if day == lastDay || List.length days > 3660 then
                List.reverse (day :: days)

            else
                step (millis + (24 * 60 * 60 * 1000)) (day :: days)
    in
    step noonMillis []


submissionsView : Time.Zone -> Int -> LoggedInModel -> Html FrontendMsg
submissionsView zone windowWidth model =
    if SeqDict.isEmpty model.submissions then
        Html.p [ Attr.style "color" Style.textFaint ] [ Html.text "No signups yet." ]

    else
        let
            pageCount : Int
            pageCount =
                (SeqDict.size model.submissions + signupsPerPage - 1) // signupsPerPage

            page : Int
            page =
                clamp 0 (pageCount - 1) model.signupsPage

            pageSubmissions : List ( Id SubmissionId, Submission )
            pageSubmissions =
                SeqDict.toList model.submissions
                    |> List.sortBy (\( _, submission ) -> -(Time.posixToMillis submission.submittedAt))
                    |> List.drop (page * signupsPerPage)
                    |> List.take signupsPerPage
        in
        Html.div []
            [ if windowWidth < 700 then
                narrowSubmissionsTable zone model pageSubmissions

              else
                wideSubmissionsTable zone model pageSubmissions
            , if pageCount > 1 then
                Html.div
                    [ Attr.style "display" "flex"
                    , Attr.style "flex-wrap" "wrap"
                    , Attr.style "align-items" "center"
                    , Attr.style "gap" "12px"
                    , Attr.style "margin-top" "16px"
                    ]
                    [ if page > 0 then
                        Style.smallButton (PressedSignupsPage (page - 1)) "Newer"

                      else
                        Html.text ""
                    , Html.span [ Attr.style "color" Style.textMuted ]
                        [ Html.text ("Page " ++ String.fromInt (page + 1) ++ " of " ++ String.fromInt pageCount) ]
                    , if page < pageCount - 1 then
                        Style.smallButton (PressedSignupsPage (page + 1)) "Older"

                      else
                        Html.text ""
                    ]

              else
                Html.text ""
            ]


signupsPerPage : Int
signupsPerPage =
    25


wideSubmissionsTable : Time.Zone -> LoggedInModel -> List ( Id SubmissionId, Submission ) -> Html FrontendMsg
wideSubmissionsTable zone model submissions =
    Html.table
        [ Attr.style "border-collapse" "collapse"
        , Attr.style "width" "100%"
        , Attr.style "table-layout" "fixed"
        , Attr.style "font-size" "15px"
        ]
        [ Html.colgroup []
            (List.map
                (\width -> Html.col [ Attr.style "width" width ] [])
                [ "20%", "20%", "26%", "17%", "17%" ]
            )
        , Html.thead []
            [ Html.tr []
                (List.map
                    (\title ->
                        Html.th
                            [ Attr.style "text-align" "left"
                            , Attr.style "vertical-align" "bottom"
                            , Attr.style "padding" "8px 4px"
                            , Attr.style "border-bottom" ("1px solid " ++ Style.borderStrong)
                            , Attr.style "overflow-wrap" "anywhere"
                            ]
                            [ Html.text title ]
                    )
                    [ "Submitted", "Name", "Email", "City", "Taking part as" ]
                )
            ]
        , Html.tbody [] (List.concatMap (wideSubmissionRows zone model) submissions)
        ]


{-| For phones, where five columns don't fit: one cell per signup, with the details on separate lines.
-}
narrowSubmissionsTable : Time.Zone -> LoggedInModel -> List ( Id SubmissionId, Submission ) -> Html FrontendMsg
narrowSubmissionsTable zone model submissions =
    Html.table
        [ Attr.style "border-collapse" "collapse"
        , Attr.style "width" "100%"
        , Attr.style "table-layout" "fixed"
        , Attr.style "font-size" "15px"
        , Attr.style "border-top" ("1px solid " ++ Style.borderStrong)
        ]
        [ Html.tbody [] (List.concatMap (narrowSubmissionRows zone model) submissions) ]


narrowSubmissionRows : Time.Zone -> LoggedInModel -> ( Id SubmissionId, Submission ) -> List (Html FrontendMsg)
narrowSubmissionRows zone model ( submissionId, submission ) =
    let
        isExpanded : Bool
        isExpanded =
            model.expandedSubmission == Just submissionId
    in
    Html.tr
        [ Html.Events.onClick (PressedSubmission submissionId)
        , Attr.style "cursor" "pointer"
        , Attr.style "border-bottom" ("1px solid " ++ Style.border)
        , Attr.style "background"
            (if isExpanded then
                Style.surface

             else
                "transparent"
            )
        ]
        [ Html.td [ Attr.style "padding" "8px 4px", Attr.style "overflow-wrap" "anywhere" ]
            [ Html.div [ Attr.style "font-weight" "600" ]
                [ Html.text (Submission.field "first_name" submission ++ " " ++ Submission.field "last_name" submission) ]
            , Html.div [] [ Html.text (Submission.field "email" submission) ]
            , Html.div [ Attr.style "font-size" "14px", Attr.style "color" Style.textMuted ]
                [ Html.text
                    (String.join " · "
                        (List.filter
                            (\text -> text /= "")
                            [ Style.dateTime zone submission.submittedAt
                            , Submission.field "city" submission
                            , Submission.involvementShort submission
                            ]
                        )
                    )
                ]
            ]
        ]
        :: (if isExpanded then
                [ Html.tr [ Attr.style "background" Style.surface ]
                    [ Html.td [ Attr.style "padding" "8px 4px 20px" ] (submissionDetails model submissionId submission) ]
                ]

            else
                []
           )


wideSubmissionRows : Time.Zone -> LoggedInModel -> ( Id SubmissionId, Submission ) -> List (Html FrontendMsg)
wideSubmissionRows zone model ( submissionId, submission ) =
    let
        isExpanded : Bool
        isExpanded =
            model.expandedSubmission == Just submissionId

        cell : String -> Html msg
        cell text =
            Html.td [ Attr.style "padding" "6px 4px", Attr.style "vertical-align" "top", Attr.style "overflow-wrap" "anywhere" ] [ Html.text text ]
    in
    Html.tr
        [ Html.Events.onClick (PressedSubmission submissionId)
        , Attr.style "cursor" "pointer"
        , Attr.style "border-bottom" ("1px solid " ++ Style.border)
        , Attr.style "background"
            (if isExpanded then
                Style.surface

             else
                "transparent"
            )
        ]
        [ cell (Style.dateTime zone submission.submittedAt)
        , cell (Submission.field "first_name" submission ++ " " ++ Submission.field "last_name" submission)
        , cell (Submission.field "email" submission)
        , cell (Submission.field "city" submission)
        , cell (Submission.involvementShort submission)
        ]
        :: (if isExpanded then
                [ Html.tr [ Attr.style "background" Style.surface ]
                    [ Html.td [ Attr.colspan 5, Attr.style "padding" "8px 4px 20px" ]
                        (submissionDetails model submissionId submission)
                    ]
                ]

            else
                []
           )


{-| Each answer sits beside its question when there's room, and below it on phones.
-}
submissionDetails : LoggedInModel -> Id SubmissionId -> Submission -> List (Html FrontendMsg)
submissionDetails model submissionId submission =
    [ Html.dl
        [ Attr.style "display" "flex"
        , Attr.style "flex-direction" "column"
        , Attr.style "gap" "8px"
        , Attr.style "margin" "0"
        ]
        (List.map
            (\( name, answer ) ->
                Html.div
                    [ Attr.style "display" "flex"
                    , Attr.style "flex-wrap" "wrap"
                    , Attr.style "column-gap" "16px"
                    ]
                    [ Html.dt
                        [ Attr.style "flex" "1 1 180px"
                        , Attr.style "max-width" "240px"
                        , Attr.style "color" Style.textFaint
                        , Attr.style "overflow-wrap" "anywhere"
                        ]
                        [ Html.text (Submission.questionLabel name) ]
                    , Html.dd
                        [ Attr.style "flex" "999 1 240px"
                        , Attr.style "min-width" "0"
                        , Attr.style "margin" "0"
                        , Attr.style "white-space" "pre-wrap"
                        , Attr.style "overflow-wrap" "anywhere"
                        ]
                        [ Html.text (Submission.answerText name answer) ]
                    ]
            )
            submission.answers
        )
    , Html.div
        [ Attr.style "margin-top" "16px"
        , Attr.style "display" "flex"
        , Attr.style "flex-wrap" "wrap"
        , Attr.style "gap" "12px"
        , Attr.style "align-items" "center"
        ]
        (if model.confirmDeleteSubmission == Just submissionId then
            [ Html.span [] [ Html.text "Delete this signup for good?" ]
            , Style.button (PressedConfirmDeleteSubmission submissionId) "Delete"
            , Style.smallButton PressedCancelDeleteSubmission "Cancel"
            ]

         else
            [ Style.smallButton (PressedDeleteSubmission submissionId) "Delete signup" ]
        )
    ]
