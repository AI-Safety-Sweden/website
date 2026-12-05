module Evergreen.V10.SecretId exposing (..)


type ServerSecret
    = ServerSecret Never


type SecretId a
    = SecretId String
