module Evergreen.V9.User exposing (..)

import Evergreen.V9.EmailAddress
import Time


type alias User =
    { name : String
    , email : Evergreen.V9.EmailAddress.EmailAddress
    , createdAt : Time.Posix
    }
