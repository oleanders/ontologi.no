module Sparql exposing (Melding(..), Modell, spørreside, resultat, arbeidsflate, init, motta, update, view)

import Dict exposing (Dict)
import Html exposing (Html, a, button, form, h1, label, main_, p, table, tbody, td, text, textarea, th, thead, tr)
import Html.Attributes as A exposing (attribute, disabled, for, href, id, rows, scope, style, type_, value)
import Html.Events exposing (onInput, onSubmit)
import Rdf exposing (Sidelenke)
import SparqlResultat exposing (Svar)


type alias Modell =
    { kontekst : Maybe Sidelenke
    , sider : Dict String Sidelenke
    , filnavn : String
    , tekst : String
    , venter : Bool
    , svar : Maybe Svar
    }


type Melding
    = Endre String
    | Kjør


innledning : String
innledning =
    (SparqlResultat.prefikser
        |> List.map (\( prefiks, navnerom ) -> "PREFIX " ++ prefiks ++ ": <" ++ navnerom ++ ">")
        |> String.join "\n"
    )
        ++ "\n\n"


alleUtsagn : String
alleUtsagn =
    "SELECT ?subjekt ?predikat ?objekt WHERE {\n  ?subjekt ?predikat ?objekt .\n}\nLIMIT 100"


klassevalg : Bool -> String -> String
klassevalg lokal variabel =
    if lokal then
        variabel ++ " a ?type .\n  VALUES ?type { owl:Class rdfs:Class }"

    else
        variabel ++ " a owl:Class ."


navnevalg : Bool -> String -> String
navnevalg lokal variabel =
    if lokal then
        "OPTIONAL { " ++ variabel ++ " rdfs:label|skos:prefLabel ?navn }"

    else
        variabel ++ " rdfs:label ?navn .\n  FILTER (lang(?navn) = \"nb\")"


forSide : Bool -> Sidelenke -> String
forSide lokal side =
    let
        gyldig tegn =
            Char.toCode tegn > 32 && not (String.contains (String.fromChar tegn) "<>\"{}|^`\\")
    in
    if not (String.all gyldig side.iri) then
        alleUtsagn

    else if side.erEmne then
        """SELECT DISTINCT ?begrep ?navn WHERE {
  ?emne (skos:broader|^skos:narrower)* <""" ++ side.iri ++ """> .
  ?begrep dcterms:subject ?emne .
  """ ++ klassevalg lokal "?begrep" ++ "\n  " ++ navnevalg lokal "?begrep" ++ """
}
ORDER BY ?navn"""

    else
        """SELECT DISTINCT ?egenskap ?navn ?rolle ?klasse WHERE {
  {
    <""" ++ side.iri ++ """> rdfs:subClassOf* ?klasse .
    ?egenskap rdfs:domain ?klasse .
    BIND("Egenskap" AS ?rolle)
  } UNION {
    BIND(<""" ++ side.iri ++ """> AS ?klasse)
    ?egenskap rdfs:range ?klasse .
    BIND("Peker hit" AS ?rolle)
  }
  """ ++ navnevalg lokal "?egenskap" ++ """
}
ORDER BY ?navn"""


init : Dict String Sidelenke -> String -> Maybe String -> Modell
init register sti valgtFil =
    let
        sider =
            Dict.values register

        lokal =
            valgtFil /= Nothing

        samsvarer side =
            if not lokal && List.member sti [ "/begrep/Service", "/begrep/service" ] then
                side.iri == "https://ontologi.no/begrep/Service"

            else
                side.sti == sti

        kontekst =
            List.filter samsvarer sider |> List.head

        spørring =
            case kontekst of
                Just side ->
                    forSide lokal side

                Nothing ->
                    if lokal && not (List.any (not << .erEmne) sider) then
                        alleUtsagn

                    else
                        (if lokal then "SELECT DISTINCT" else "SELECT")
                            ++ " ?klasse ?navn WHERE {\n  " ++ klassevalg lokal "?klasse"
                            ++ "\n  " ++ navnevalg lokal "?klasse" ++ "\n}\nORDER BY ?navn"
    in
    { kontekst = kontekst
    , sider = if lokal then register else Dict.empty
    , filnavn = Maybe.withDefault "ontologi.ttl" valgtFil
    , tekst = innledning ++ spørring
    , venter = False
    , svar = Nothing
    }


update : Melding -> Modell -> ( Modell, Maybe String )
update melding modell =
    case melding of
        Endre ny ->
            ( { modell | tekst = ny }, Nothing )

        Kjør ->
            if modell.venter || String.isEmpty (String.trim modell.tekst) then
                ( modell, Nothing )

            else
                ( { modell | venter = True, svar = Nothing }, Just modell.tekst )


motta : Svar -> Modell -> Modell
motta svar modell =
    { modell | svar = Just svar, venter = False }


view : Modell -> Html Melding
view modell =
    main_ []
        [ p []
            [ case modell.kontekst of
                Just side ->
                    a [ href side.sti ] [ text "Tilbake til siden" ]

                Nothing ->
                    a [ href "/" ] [ text "Tilbake til ontologien" ]
            ]
        , h1 [] [ text "SPARQL" ]
        , arbeidsflate modell
        ]


arbeidsflate : Modell -> Html Melding
arbeidsflate modell =
    Html.div [ A.class "sparql-oppslag" ]
        [ spørreside modell
        , Html.section [ A.class "svarside", attribute "aria-label" "Resultat" ]
            [ Html.h3 [] [ text "Resultat" ]
            , resultat modell
            ]
        ]


spørreside : Modell -> Html Melding
spørreside modell =
    Html.div [ A.class "spørreside" ]
        [ p [] [ text ("Spørringen kjøres lokalt mot " ++ modell.filnavn ++ ".") ]
        , redigering modell
        ]


redigering : Modell -> Html Melding
redigering modell =
    form [ onSubmit Kjør ]
        [ label [ for "sparql" ] [ text "Spørring" ]
        , p []
            [ textarea
                [ id "sparql", onInput Endre, value modell.tekst, rows 16, style "width" "100%", style "box-sizing" "border-box", attribute "spellcheck" "false" ]
                []
            ]
        , button [ type_ "submit", disabled (modell.venter || String.isEmpty (String.trim modell.tekst)) ] [ text "Kjør spørring" ]
        ]


resultat : Modell -> Html Melding
resultat modell =
    let
        visFelt felt =
            let
                iri =
                    Maybe.withDefault felt.tekst felt.iri
            in
            td []
                [ case Dict.get iri modell.sider of
                    Just side ->
                        a [ href side.sti, A.title iri ] [ text felt.tekst ]

                    Nothing ->
                        case felt.iri of
                            Just url ->
                                a [ href url, A.title url ] [ text felt.tekst ]

                            Nothing ->
                                text felt.tekst
                ]
    in
    Html.div []
        [ p [ attribute "role" "status" ]
            [ text
                (if modell.venter then
                    "Kjører spørring …"

                 else
                    case modell.svar of
                        Just svar ->
                            if not (String.isEmpty svar.feil) then
                                svar.feil

                            else if svar.avkortet then
                                "Viser de første " ++ String.fromInt (List.length svar.rader) ++ " radene."

                            else if List.length svar.rader == 1 then
                                "1 rad."

                            else
                                String.fromInt (List.length svar.rader) ++ " rader."

                        Nothing ->
                            "Kjør spørringen for å se resultatet."
                )
            ]
        , case modell.svar of
            Just svar ->
                if List.isEmpty svar.kolonner || not (String.isEmpty svar.feil) then
                    text ""

                else
                    Html.div [ style "overflow-x" "auto" ]
                        [ table [ attribute "aria-label" "Resultat" ]
                            [ thead [] [ tr [] (List.map (\navn -> th [ scope "col" ] [ text navn ]) svar.kolonner) ]
                            , tbody [] (List.map (\rad -> tr [] (List.map visFelt rad)) svar.rader)
                            ]
                        ]

            Nothing ->
                text ""
        ]
