module FormProgress exposing (FormProgress, maxRecords)

{-| How far one visit to the signup form got. The browser makes up a random id when the form opens
and reports how many questions have something in them. It never sends what was typed: people who
don't submit haven't agreed to us storing their answers.
-}

import Time


type alias FormProgress =
    { openedAt : Time.Posix
    , answered : Int
    , finished : Bool
    }


{-| New visits are ignored once there are this many, so the backend can't be filled up by someone
posting made up ids.
-}
maxRecords : Int
maxRecords =
    100000
