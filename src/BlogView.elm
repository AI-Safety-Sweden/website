module BlogView exposing (BlogView, maxRecords)

{-| One visit to the blog or a blog post on the website. The browser makes up a random id when the
page opens and reports how long the page has been visible and how far down its content the reader
has scrolled. Nothing identifying the reader is stored.
-}

import Time


type alias BlogView =
    { path : String
    , openedAt : Time.Posix
    , seconds : Int
    , scrollPercent : Int
    }


{-| New visits are ignored once there are this many, so the backend can't be filled up by someone
posting made up ids.
-}
maxRecords : Int
maxRecords =
    200000
