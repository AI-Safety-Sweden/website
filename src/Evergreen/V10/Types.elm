module Evergreen.V10.Types exposing (..)

import Effect.Browser
import Effect.Browser.Navigation
import Effect.Lamdera
import Evergreen.V10.EmailAddress
import Evergreen.V10.FormProgress
import Evergreen.V10.Id
import Evergreen.V10.LoginForm
import Evergreen.V10.Postmark
import Evergreen.V10.SecretId
import Evergreen.V10.Submission
import Evergreen.V10.User
import Evergreen.V10.UserTable
import SeqDict
import Time
import Url


type alias LoggedInModel =
    { userId : Evergreen.V10.Id.Id Evergreen.V10.Id.UserId
    , users : SeqDict.SeqDict (Evergreen.V10.Id.Id Evergreen.V10.Id.UserId) Evergreen.V10.User.User
    , submissions : SeqDict.SeqDict (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId) Evergreen.V10.Submission.Submission
    , userTable : Evergreen.V10.UserTable.UserTable
    , userTableError : Maybe Evergreen.V10.UserTable.UsersChangeError
    , notifyOnSignup : Bool
    , expandedSubmission : Maybe (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId)
    , confirmDeleteSubmission : Maybe (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId)
    , hoveredChartDay : Maybe String
    , formProgress : List Evergreen.V10.FormProgress.FormProgress
    , hoveredProgressBar : Maybe Int
    , signupsPage : Int
    }


type Page
    = CheckingLogin
    | NotLoggedIn Evergreen.V10.LoginForm.LoginForm
    | LoggedIn LoggedInModel


type alias FrontendModel =
    { key : Effect.Browser.Navigation.Key
    , zone : Time.Zone
    , time : Time.Posix
    , page : Page
    , windowWidth : Int
    }


type alias PendingLogin =
    { creationTime : Time.Posix
    , userId : Evergreen.V10.Id.Id Evergreen.V10.Id.UserId
    , loginAttempts : Int
    , loginCode : Int
    }


type alias SignupNotifications =
    { lastSentAt : Maybe Time.Posix
    , pending : List (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId)
    }


type alias BackendModel =
    { users : SeqDict.SeqDict (Evergreen.V10.Id.Id Evergreen.V10.Id.UserId) Evergreen.V10.User.User
    , recentLoginEmails : SeqDict.SeqDict (Evergreen.V10.Id.Id Evergreen.V10.Id.UserId) (List Time.Posix)
    , sessions : SeqDict.SeqDict Effect.Lamdera.SessionId (Evergreen.V10.Id.Id Evergreen.V10.Id.UserId)
    , pendingLogins : SeqDict.SeqDict Effect.Lamdera.SessionId PendingLogin
    , submissions : SeqDict.SeqDict (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId) Evergreen.V10.Submission.Submission
    , signupNotifications : SeqDict.SeqDict (Evergreen.V10.Id.Id Evergreen.V10.Id.UserId) SignupNotifications
    , formProgress : SeqDict.SeqDict String Evergreen.V10.FormProgress.FormProgress
    , secretCounter : Int
    , serverSecret : Evergreen.V10.SecretId.SecretId Evergreen.V10.SecretId.ServerSecret
    }


type FrontendMsg
    = UrlClicked Effect.Browser.UrlRequest
    | UrlChanged Url.Url
    | GotZone Time.Zone
    | GotTime Time.Posix
    | GotWindowWidth Int
    | LoginFormMsg Evergreen.V10.LoginForm.Msg
    | PressedLogOut
    | UserTableMsg Evergreen.V10.UserTable.Msg
    | PressedSaveUserChanges
    | PressedExportSignups
    | ToggledNotifyOnSignup Bool
    | PressedSubmission (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId)
    | PressedDeleteSubmission (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId)
    | PressedConfirmDeleteSubmission (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId)
    | PressedCancelDeleteSubmission
    | HoveredChartDay String
    | UnhoveredChart
    | HoveredProgressBar Int
    | UnhoveredProgressChart
    | PressedSignupsPage Int


type ToBackend
    = CheckLoginRequest
    | GetLoginCodeRequest Evergreen.V10.EmailAddress.EmailAddress
    | LoginWithCodeRequest Int
    | LogOutRequest
    | ChangeUsersRequest Evergreen.V10.UserTable.UserChanges
    | DeleteSubmissionRequest (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId)
    | SetNotifyOnSignupRequest Bool


type BackendMsg
    = GotTimeForUpdateFromFrontend Effect.Lamdera.SessionId Effect.Lamdera.ClientId ToBackend Time.Posix
    | SentLoginEmail (Result Evergreen.V10.Postmark.SendEmailError ())
    | SubmissionReceived (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId)
    | GotTimeForSubmission (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId) Time.Posix
    | CheckSignupNotifications Time.Posix
    | SentSignupNotification (Result Evergreen.V10.Postmark.SendEmailError ())
    | SentSignupConfirmation (Result Evergreen.V10.Postmark.SendEmailError ())


type alias AdminData =
    { userId : Evergreen.V10.Id.Id Evergreen.V10.Id.UserId
    , users : SeqDict.SeqDict (Evergreen.V10.Id.Id Evergreen.V10.Id.UserId) Evergreen.V10.User.User
    , submissions : SeqDict.SeqDict (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId) Evergreen.V10.Submission.Submission
    , notifyOnSignup : Bool
    , formProgress : List Evergreen.V10.FormProgress.FormProgress
    }


type ToFrontend
    = CheckLoginResponse (Result () AdminData)
    | GetLoginCodeRateLimited
    | EmailNotAllowedResponse
    | LoginWithCodeResponse (Result Int AdminData)
    | LoggedOutResponse
    | UsersChanged (SeqDict.SeqDict (Evergreen.V10.Id.Id Evergreen.V10.Id.UserId) Evergreen.V10.User.User)
    | ChangeUsersRejected Evergreen.V10.UserTable.UsersChangeError
    | SubmissionAdded (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId) Evergreen.V10.Submission.Submission
    | SubmissionDeleted (Evergreen.V10.Id.Id Evergreen.V10.Id.SubmissionId)
    | NotifyOnSignupChanged Bool
