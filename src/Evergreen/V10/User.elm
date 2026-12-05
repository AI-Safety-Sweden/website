module Evergreen.V10.User exposing (..)

import Evergreen.V10.EmailAddress
import Time


type alias User =
    { name : String
    , email : Evergreen.V10.EmailAddress.EmailAddress
    , createdAt : Time.Posix
    }
