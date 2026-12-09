module SparqlResultat exposing (Svar, les)

import Json.Decode as D
import Json.Encode as E
import Rdf exposing (Ledd)


type alias Svar =
    { kolonner : List String, rader : List (List String), avkortet : Bool, feil : String }


les : D.Value -> Svar
les verdi =
    case D.decodeValue dekoder verdi of
        Ok svar ->
            svar

        Err _ ->
            medFeil "Kunne ikke lese svaret fra SPARQL-motoren."


medFeil : String -> Svar
medFeil melding =
    Svar [] [] False melding


dekoder : D.Decoder Svar
dekoder =
    D.oneOf
        [ D.map medFeil (D.field "feil" D.string)
        , D.map
            (\ja ->
                Svar [ "Svar" ]
                    [ [ if ja then
                            "Sant"

                        else
                            "Usant"
                      ]
                    ]
                    False
                    ""
            )
            (D.field "boolsk" D.bool)
        , D.map3 (\kolonner rader avkortet -> Svar kolonner rader avkortet "")
            (D.oneOf [ D.field "variabler" (D.list D.string), D.succeed [ "Subjekt", "Predikat", "Objekt" ] ])
            (D.field "rader" (D.list (D.list celle)))
            (D.field "avkortet" D.bool)
        ]


celle : D.Decoder String
celle =
    D.oneOf
        [ D.null "—"
        , D.map4 Ledd
            (D.field "slag" D.string)
            (D.field "verdi" D.string)
            (D.field "språk" (D.nullable D.string))
            (D.field "datatype" (D.nullable D.string))
            |> D.map visLedd
        ]


visLedd : Ledd -> String
visLedd ledd =
    case ledd.slag of
        "BlankNode" ->
            "_:" ++ ledd.verdi

        "Literal" ->
            let
                sitert =
                    E.encode 0 (E.string ledd.verdi)
            in
            case ( ledd.språk, ledd.datatype ) of
                ( Just språk, _ ) ->
                    sitert ++ "@" ++ språk

                ( Nothing, Just datatype ) ->
                    if datatype == "http://www.w3.org/2001/XMLSchema#string" then
                        sitert

                    else
                        sitert ++ "^^<" ++ datatype ++ ">"

                _ ->
                    sitert

        _ ->
            ledd.verdi
