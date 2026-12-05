module Evergreen.V9.FormProgress exposing (..)

import Time


type alias FormProgress =
    { openedAt : Time.Posix
    , answered : Int
    , finished : Bool
    }
