port module SparqlPort exposing (apneHefte, kjorSparql, mottaSparql)

import Json.Decode exposing (Value)


port kjorSparql : String -> Cmd msg


port mottaSparql : (Value -> msg) -> Sub msg


port apneHefte : () -> Cmd msg
