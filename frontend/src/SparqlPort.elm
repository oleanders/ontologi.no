port module SparqlPort exposing (kjorSparql, mottaSparql)

import Json.Decode exposing (Value)


port kjorSparql : String -> Cmd msg


port mottaSparql : (Value -> msg) -> Sub msg
