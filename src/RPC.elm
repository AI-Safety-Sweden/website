module RPC exposing (lamdera_handleEndpoints)

{-| HTTP endpoints, reached at `/_r/<endpoint>`. Lamdera calls `lamdera_handleEndpoints` for them.
-}

import BlogView
import Env
import FormProgress exposing (FormProgress)
import Id
import Iso8601
import Json.Decode
import Json.Encode
import LamderaRPC exposing (HttpBody(..), HttpRequest, RPCResult(..))
import SeqDict
import Submission
import Task
import Time
import Types exposing (BackendModel, BackendMsg(..))


lamdera_handleEndpoints : Json.Encode.Value -> HttpRequest -> BackendModel -> ( RPCResult, BackendModel, Cmd BackendMsg )
lamdera_handleEndpoints _ request model =
    case request.endpoint of
        "signup" ->
            signup request model

        "form-progress" ->
            formProgress request model

        "blog-view" ->
            blogView request model

        _ ->
            ( ResultRaw 404 "Not Found" [] (BodyString "Unknown endpoint"), model, Cmd.none )


{-| The website's signup form posts to its Netlify function, which forwards the signup here.
-}
signup : HttpRequest -> BackendModel -> ( RPCResult, BackendModel, Cmd BackendMsg )
signup request model =
    case request.body of
        BodyJson json ->
            case Json.Decode.decodeValue Submission.decoder json of
                Ok { secret, submission } ->
                    if secret /= Env.signupSecret then
                        ( ResultRaw 401 "Unauthorized" [] (BodyString "Wrong secret"), model, Cmd.none )

                    else if isRepeat submission model then
                        ( ResultJson (Json.Encode.object [ ( "ok", Json.Encode.bool True ), ( "duplicate", Json.Encode.bool True ) ])
                        , model
                        , Cmd.none
                        )

                    else
                        let
                            submissionId : Id.Id Id.SubmissionId
                            submissionId =
                                SeqDict.keys model.submissions
                                    |> List.map Id.toInt
                                    |> List.maximum
                                    |> Maybe.withDefault -1
                                    |> (+) 1
                                    |> Id.fromInt
                        in
                        ( ResultJson (Json.Encode.object [ ( "ok", Json.Encode.bool True ) ])
                        , { model
                            | submissions = SeqDict.insert submissionId submission model.submissions
                            , formProgress = markFinished json submission model.formProgress
                          }
                        , Task.perform (\() -> SubmissionReceived submissionId) (Task.succeed ())
                        )

                Err error ->
                    ( ResultRaw 400 "Bad Request" [] (BodyString (Json.Decode.errorToString error)), model, Cmd.none )

        _ ->
            ( ResultRaw 400 "Bad Request" [] (BodyString "Expected a JSON body"), model, Cmd.none )


{-| True if the latest signup from the same email has exactly the same answers. People sometimes
press "Sign up" again while the first press is still being sent, which would otherwise store it twice.
-}
isRepeat : Submission.Submission -> BackendModel -> Bool
isRepeat submission model =
    let
        email : String
        email =
            normalizeEmail (Submission.field "email" submission)
    in
    case
        SeqDict.values model.submissions
            |> List.filter (\previous -> normalizeEmail (Submission.field "email" previous) == email)
            |> List.sortBy (\previous -> Time.posixToMillis previous.submittedAt)
            |> List.reverse
    of
        latest :: _ ->
            latest.answers == submission.answers

        [] ->
            False


normalizeEmail : String -> String
normalizeEmail email =
    String.toLower (String.trim email)


{-| The signup form sends its progress id along with the answers, so the visit it came from counts as finished.
-}
markFinished : Json.Decode.Value -> Submission.Submission -> SeqDict.SeqDict String FormProgress -> SeqDict.SeqDict String FormProgress
markFinished json submission progress =
    case Json.Decode.decodeValue (Json.Decode.field "progressId" Json.Decode.string) json of
        Ok progressId ->
            if isValidProgressId progressId then
                case SeqDict.get progressId progress of
                    Just visit ->
                        SeqDict.insert progressId { visit | finished = True } progress

                    Nothing ->
                        SeqDict.insert
                            progressId
                            { openedAt = submission.submittedAt, answered = List.length submission.answers, finished = True }
                            progress

            else
                progress

        Err _ ->
            progress


{-| The signup form posts here (through its Netlify function) when it opens, and again each time
more of its questions have an answer. Only the number of answered questions is sent, never the answers.
-}
formProgress : HttpRequest -> BackendModel -> ( RPCResult, BackendModel, Cmd BackendMsg )
formProgress request model =
    case request.body of
        BodyJson json ->
            case Json.Decode.decodeValue decodeFormProgress json of
                Ok { secret, id, answered, at } ->
                    if secret /= Env.signupSecret then
                        ( ResultRaw 401 "Unauthorized" [] (BodyString "Wrong secret"), model, Cmd.none )

                    else if not (isValidProgressId id) || answered < 0 || answered > 100 then
                        ( ResultRaw 400 "Bad Request" [] (BodyString "Invalid progress"), model, Cmd.none )

                    else
                        case SeqDict.get id model.formProgress of
                            Just visit ->
                                ( ResultJson (Json.Encode.object [ ( "ok", Json.Encode.bool True ) ])
                                , { model | formProgress = SeqDict.insert id { visit | answered = max answered visit.answered } model.formProgress }
                                , Cmd.none
                                )

                            Nothing ->
                                if SeqDict.size model.formProgress >= FormProgress.maxRecords then
                                    ( ResultJson (Json.Encode.object [ ( "ok", Json.Encode.bool False ) ]), model, Cmd.none )

                                else
                                    ( ResultJson (Json.Encode.object [ ( "ok", Json.Encode.bool True ) ])
                                    , { model
                                        | formProgress =
                                            SeqDict.insert id { openedAt = at, answered = answered, finished = False } model.formProgress
                                      }
                                    , Cmd.none
                                    )

                Err error ->
                    ( ResultRaw 400 "Bad Request" [] (BodyString (Json.Decode.errorToString error)), model, Cmd.none )

        _ ->
            ( ResultRaw 400 "Bad Request" [] (BodyString "Expected a JSON body"), model, Cmd.none )


decodeFormProgress : Json.Decode.Decoder { secret : String, id : String, answered : Int, at : Time.Posix }
decodeFormProgress =
    Json.Decode.map4
        (\secret id answered at -> { secret = secret, id = id, answered = answered, at = at })
        (Json.Decode.field "secret" Json.Decode.string)
        (Json.Decode.field "id" Json.Decode.string)
        (Json.Decode.field "answered" Json.Decode.int)
        (Json.Decode.field "at" Iso8601.decoder)


isValidProgressId : String -> Bool
isValidProgressId id =
    String.length id >= 8 && String.length id <= 64 && String.all Char.isAlphaNum id


{-| The website's blog pages post here (through a Netlify function) when they open, and again when
they're hidden or left, with how long the page has been visible and how far down it was scrolled.
-}
blogView : HttpRequest -> BackendModel -> ( RPCResult, BackendModel, Cmd BackendMsg )
blogView request model =
    case request.body of
        BodyJson json ->
            case Json.Decode.decodeValue decodeBlogView json of
                Ok { secret, id, path, seconds, scrollPercent, at } ->
                    if secret /= Env.signupSecret then
                        ( ResultRaw 401 "Unauthorized" [] (BodyString "Wrong secret"), model, Cmd.none )

                    else if
                        not (isValidProgressId id)
                            || not (String.startsWith "/blog" path)
                            || String.length path
                            > 120
                            || seconds
                            < 0
                            || scrollPercent
                            < 0
                            || scrollPercent
                            > 100
                    then
                        ( ResultRaw 400 "Bad Request" [] (BodyString "Invalid blog view"), model, Cmd.none )

                    else
                        case SeqDict.get id model.blogViews of
                            Just visit ->
                                ( ResultJson (Json.Encode.object [ ( "ok", Json.Encode.bool True ) ])
                                , { model
                                    | blogViews =
                                        SeqDict.insert
                                            id
                                            { visit
                                                | seconds = max seconds visit.seconds
                                                , scrollPercent = max scrollPercent visit.scrollPercent
                                            }
                                            model.blogViews
                                  }
                                , Cmd.none
                                )

                            Nothing ->
                                if SeqDict.size model.blogViews >= BlogView.maxRecords then
                                    ( ResultJson (Json.Encode.object [ ( "ok", Json.Encode.bool False ) ]), model, Cmd.none )

                                else
                                    ( ResultJson (Json.Encode.object [ ( "ok", Json.Encode.bool True ) ])
                                    , { model
                                        | blogViews =
                                            SeqDict.insert
                                                id
                                                { path = path, openedAt = at, seconds = seconds, scrollPercent = scrollPercent }
                                                model.blogViews
                                      }
                                    , Cmd.none
                                    )

                Err error ->
                    ( ResultRaw 400 "Bad Request" [] (BodyString (Json.Decode.errorToString error)), model, Cmd.none )

        _ ->
            ( ResultRaw 400 "Bad Request" [] (BodyString "Expected a JSON body"), model, Cmd.none )


decodeBlogView : Json.Decode.Decoder { secret : String, id : String, path : String, seconds : Int, scrollPercent : Int, at : Time.Posix }
decodeBlogView =
    Json.Decode.map6
        (\secret id path seconds scrollPercent at ->
            { secret = secret, id = id, path = path, seconds = seconds, scrollPercent = scrollPercent, at = at }
        )
        (Json.Decode.field "secret" Json.Decode.string)
        (Json.Decode.field "id" Json.Decode.string)
        (Json.Decode.field "path" Json.Decode.string)
        (Json.Decode.field "seconds" Json.Decode.int)
        (Json.Decode.field "scroll" Json.Decode.int)
        (Json.Decode.field "at" Iso8601.decoder)
