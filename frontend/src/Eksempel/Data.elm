module Eksempel.Data exposing (Eksempel, Felt, Node)

import Rdf exposing (Ledd)


type alias Eksempel =
    { id : String, turtle : String, noder : List Node }


type alias Node =
    { id : String, typer : List String, felter : List Felt }


type alias Felt =
    { iri : String, objekt : Ledd }
