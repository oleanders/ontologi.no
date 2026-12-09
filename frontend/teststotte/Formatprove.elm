port module Formatprove exposing (main)

import Eksempler exposing (Eksempel)
import Formatvalg exposing (Format)
import Json.Decode as D
import Klasseformater
import Platform
import Rdf exposing (Sidelenke, Utsagn)
import SparqlResultat


type alias Flagg =
    { utsagn : List Utsagn
    , sider : List Sidelenke
    , iri : String
    , turtle : String
    , eksempler : List Eksempel
    , sparql : List D.Value
    }


type alias Tekstformat =
    { navn : String, kode : String }


port ferdig :
    { klasse : List Tekstformat
    , eksempler : List (List Tekstformat)
    , sparql : List SparqlResultat.Svar
    }
    -> Cmd msg


main : Program Flagg () Never
main =
    Platform.worker
        { init =
            \flagg ->
                let
                    graf =
                        Rdf.fraUtsagn flagg.sider flagg.utsagn

                    les : Format -> Tekstformat
                    les format =
                        Tekstformat format.navn (format.kode ())
                in
                ( ()
                , ferdig
                    { klasse = List.map les (Klasseformater.formater graf flagg.iri flagg.turtle)
                    , eksempler = List.map (Eksempler.formater (Rdf.navn graf) >> List.map les) flagg.eksempler
                    , sparql = List.map SparqlResultat.les flagg.sparql
                    }
                )
        , update = never
        , subscriptions = always Sub.none
        }
