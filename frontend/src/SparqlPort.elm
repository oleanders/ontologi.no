port module SparqlPort exposing (kjorSparql, mottaSparql)


port kjorSparql : String -> Cmd msg


port mottaSparql :
    ({ kolonner : List String, rader : List (List String), avkortet : Bool, feil : String } -> msg)
    -> Sub msg
