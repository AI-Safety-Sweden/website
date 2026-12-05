module Evergreen.V9.Types exposing (..)

import Effect.Browser
import Effect.Browser.Navigation
import Effect.Lamdera
import Evergreen.V9.EmailAddress
import Evergreen.V9.FormProgress
import Evergreen.V9.Id
import Evergreen.V9.LoginForm
import Evergreen.V9.Postmark
import Evergreen.V9.SecretId
import Evergreen.V9.Submission
import Evergreen.V9.User
import Evergreen.V9.UserTable
import SeqDict
import Time
import Url


type alias LoggedInModel =
    { userId : Evergreen.V9.Id.Id Evergreen.V9.Id.UserId
    , users : SeqDict.SeqDict (Evergreen.V9.Id.Id Evergreen.V9.Id.UserId) Evergreen.V9.User.User
    , submissions : SeqDict.SeqDict (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId) Evergreen.V9.Submission.Submission
    , userTable : Evergreen.V9.UserTable.UserTable
    , userTableError : Maybe Evergreen.V9.UserTable.UsersChangeError
    , notifyOnSignup : Bool
    , expandedSubmission : Maybe (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId)
    , confirmDeleteSubmission : Maybe (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId)
    , hoveredChartDay : Maybe String
    , formProgress : List Evergreen.V9.FormProgress.FormProgress
    , hoveredProgressBar : Maybe Int
    }


type Page
    = CheckingLogin
    | NotLoggedIn Evergreen.V9.LoginForm.LoginForm
    | LoggedIn LoggedInModel


type alias FrontendModel =
    { key : Effect.Browser.Navigation.Key
    , zone : Time.Zone
    , time : Time.Posix
    , page : Page
    }


type alias PendingLogin =
    { creationTime : Time.Posix
    , userId : Evergreen.V9.Id.Id Evergreen.V9.Id.UserId
    , loginAttempts : Int
    , loginCode : Int
    }


type alias SignupNotifications =
    { lastSentAt : Maybe Time.Posix
    , pending : List (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId)
    }


type alias BackendModel =
    { users : SeqDict.SeqDict (Evergreen.V9.Id.Id Evergreen.V9.Id.UserId) Evergreen.V9.User.User
    , recentLoginEmails : SeqDict.SeqDict (Evergreen.V9.Id.Id Evergreen.V9.Id.UserId) (List Time.Posix)
    , sessions : SeqDict.SeqDict Effect.Lamdera.SessionId (Evergreen.V9.Id.Id Evergreen.V9.Id.UserId)
    , pendingLogins : SeqDict.SeqDict Effect.Lamdera.SessionId PendingLogin
    , submissions : SeqDict.SeqDict (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId) Evergreen.V9.Submission.Submission
    , signupNotifications : SeqDict.SeqDict (Evergreen.V9.Id.Id Evergreen.V9.Id.UserId) SignupNotifications
    , formProgress : SeqDict.SeqDict String Evergreen.V9.FormProgress.FormProgress
    , secretCounter : Int
    , serverSecret : Evergreen.V9.SecretId.SecretId Evergreen.V9.SecretId.ServerSecret
    }


type FrontendMsg
    = UrlClicked Effect.Browser.UrlRequest
    | UrlChanged Url.Url
    | GotZone Time.Zone
    | GotTime Time.Posix
    | LoginFormMsg Evergreen.V9.LoginForm.Msg
    | PressedLogOut
    | UserTableMsg Evergreen.V9.UserTable.Msg
    | PressedSaveUserChanges
    | PressedExportSignups
    | ToggledNotifyOnSignup Bool
    | PressedSubmission (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId)
    | PressedDeleteSubmission (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId)
    | PressedConfirmDeleteSubmission (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId)
    | PressedCancelDeleteSubmission
    | HoveredChartDay String
    | UnhoveredChart
    | HoveredProgressBar Int
    | UnhoveredProgressChart


type ToBackend
    = CheckLoginRequest
    | GetLoginCodeRequest Evergreen.V9.EmailAddress.EmailAddress
    | LoginWithCodeRequest Int
    | LogOutRequest
    | ChangeUsersRequest Evergreen.V9.UserTable.UserChanges
    | DeleteSubmissionRequest (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId)
    | SetNotifyOnSignupRequest Bool


type BackendMsg
    = GotTimeForUpdateFromFrontend Effect.Lamdera.SessionId Effect.Lamdera.ClientId ToBackend Time.Posix
    | SentLoginEmail (Result Evergreen.V9.Postmark.SendEmailError ())
    | SubmissionReceived (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId)
    | GotTimeForSubmission (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId) Time.Posix
    | CheckSignupNotifications Time.Posix
    | SentSignupNotification (Result Evergreen.V9.Postmark.SendEmailError ())
    | SentSignupConfirmation (Result Evergreen.V9.Postmark.SendEmailError ())


type alias AdminData =
    { userId : Evergreen.V9.Id.Id Evergreen.V9.Id.UserId
    , users : SeqDict.SeqDict (Evergreen.V9.Id.Id Evergreen.V9.Id.UserId) Evergreen.V9.User.User
    , submissions : SeqDict.SeqDict (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId) Evergreen.V9.Submission.Submission
    , notifyOnSignup : Bool
    , formProgress : List Evergreen.V9.FormProgress.FormProgress
    }


type ToFrontend
    = CheckLoginResponse (Result () AdminData)
    | GetLoginCodeRateLimited
    | EmailNotAllowedResponse
    | LoginWithCodeResponse (Result Int AdminData)
    | LoggedOutResponse
    | UsersChanged (SeqDict.SeqDict (Evergreen.V9.Id.Id Evergreen.V9.Id.UserId) Evergreen.V9.User.User)
    | ChangeUsersRejected Evergreen.V9.UserTable.UsersChangeError
    | SubmissionAdded (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId) Evergreen.V9.Submission.Submission
    | SubmissionDeleted (Evergreen.V9.Id.Id Evergreen.V9.Id.SubmissionId)
    | NotifyOnSignupChanged Bool
