module Evergreen.V10.LoginForm exposing (..)

import Evergreen.V10.EmailAddress


type EmailProblem
    = RateLimited
    | NotAllowed


type alias EnterEmail2 =
    { email : String
    , pressedSubmit : Bool
    , problem : Maybe EmailProblem
    }


type alias EnterLoginCode2 =
    { sentTo : Evergreen.V10.EmailAddress.EmailAddress
    , code : String
    , checking : Maybe Int
    , invalidCodes : List Int
    }


type LoginForm
    = EnterEmail EnterEmail2
    | EnterLoginCode EnterLoginCode2


type Msg
    = TypedEmail String
    | PressedSubmitEmail
    | TypedLoginCode String
    | PressedCancelLogin
