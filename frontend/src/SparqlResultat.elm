module SparqlResultat exposing (Svar, les, prefikser, tilCelle)

import Json.Decode as D
import Json.Encode as E
import Rdf exposing (Ledd)


type alias Svar =
    { kolonner : List String, rader : List (List Celle), avkortet : Bool, feil : String }


type alias Celle =
    { tekst : String, iri : Maybe String }


prefikser : List ( String, String )
prefikser =
    [ ( "begrep", Rdf.begrep )
    , ( "tema", "https://ontologi.no/tema/" )
    , ( "rdf", "http://www.w3.org/1999/02/22-rdf-syntax-ns#" )
    , ( "rdfs", "http://www.w3.org/2000/01/rdf-schema#" )
    , ( "owl", "http://www.w3.org/2002/07/owl#" )
    , ( "skos", "http://www.w3.org/2004/02/skos/core#" )
    , ( "dcterms", "http://purl.org/dc/terms/" )
    , ( "xsd", Rdf.xsd )
    ]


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
                    [ [ Celle
                            (if ja then
                                "Sant"

                             else
                                "Usant"
                            )
                            Nothing ]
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


celle : D.Decoder Celle
celle =
    D.oneOf
        [ D.null (Celle "—" Nothing)
        , D.map4 Ledd
            (D.field "slag" D.string)
            (D.field "verdi" D.string)
            (D.field "språk" (D.nullable D.string))
            (D.field "datatype" (D.nullable D.string))
            |> D.map tilCelle
        ]


tilCelle : Ledd -> Celle
tilCelle ledd =
    if ledd.slag == "NamedNode" then
        let
            kort ( prefiks, navnerom ) =
                let
                    navn =
                        String.dropLeft (String.length navnerom) ledd.verdi
                in
                if String.startsWith navnerom ledd.verdi && not (String.isEmpty navn) && String.all (\tegn -> Char.isAlphaNum tegn || tegn == '_' || tegn == '-') navn then
                    Just (Celle (prefiks ++ ":" ++ navn) (Just ledd.verdi))

                else
                    Nothing
        in
        List.filterMap kort prefikser
            |> List.head
            |> Maybe.withDefault (Celle ledd.verdi Nothing)

    else
        Celle (visLedd ledd) Nothing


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
