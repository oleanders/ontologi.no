module Sparql exposing (Melding, Modell, Svar, forSide, init, motta, update, view)

import Html exposing (Html, a, button, caption, form, h1, label, main_, p, table, tbody, td, text, textarea, th, thead, tr)
import Html.Attributes exposing (attribute, disabled, for, href, id, rows, scope, style, type_, value)
import Html.Events exposing (onInput, onSubmit)
import Rdf exposing (Sidelenke)


type alias Svar =
    { kolonner : List String
    , rader : List (List String)
    , avkortet : Bool
    , feil : String
    }


type alias Modell =
    { kontekst : Maybe Sidelenke
    , tekst : String
    , venter : Bool
    , svar : Maybe Svar
    }


type Melding
    = Endre String
    | Kjør


innledning : String
innledning =
    """PREFIX begrep: <https://ontologi.no/begrep/>
PREFIX tema: <https://ontologi.no/tema/>
PREFIX rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns#>
PREFIX rdfs: <http://www.w3.org/2000/01/rdf-schema#>
PREFIX owl: <http://www.w3.org/2002/07/owl#>
PREFIX skos: <http://www.w3.org/2004/02/skos/core#>
PREFIX dcterms: <http://purl.org/dc/terms/>

"""


forSide : Sidelenke -> String
forSide side =
    innledning
        ++ (if side.erEmne then
                """SELECT DISTINCT ?begrep ?navn WHERE {
  ?emne skos:broader* <""" ++ side.iri ++ """> .
  ?begrep a owl:Class ; dcterms:subject ?emne ; rdfs:label ?navn .
  FILTER (lang(?navn) = "nb")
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
  ?egenskap rdfs:label ?navn .
  FILTER (lang(?navn) = "nb")
}
ORDER BY ?navn"""
           )


init : List Sidelenke -> String -> Modell
init sider sti =
    let
        samsvarer side =
            if List.member sti [ "/begrep/Service", "/begrep/service" ] then
                side.iri == "https://ontologi.no/begrep/Service"

            else
                side.sti == sti

        kontekst =
            List.filter samsvarer sider |> List.head
    in
    { kontekst = kontekst
    , tekst =
        Maybe.map forSide kontekst
            |> Maybe.withDefault
                (innledning
                    ++ """SELECT ?klasse ?navn WHERE {
  ?klasse a owl:Class ; rdfs:label ?navn .
  FILTER (lang(?navn) = "nb")
}
ORDER BY ?navn"""
                )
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
        , p [] [ text "Spør i ontologi.ttl. Spørringen kjøres i nettleseren, uten å endre eller sende modellen." ]
        , form [ onSubmit Kjør ]
            [ label [ for "sparql" ] [ text "Spørring" ]
            , p []
                [ textarea
                    [ id "sparql", onInput Endre, value modell.tekst, rows 16, style "width" "100%", style "box-sizing" "border-box", attribute "spellcheck" "false" ]
                    []
                ]
            , button [ type_ "submit", disabled (modell.venter || String.isEmpty (String.trim modell.tekst)) ] [ text "Kjør spørring" ]
            ]
        , p [ attribute "role" "status" ]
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

                            else
                                String.fromInt (List.length svar.rader) ++ " rader."

                        Nothing ->
                            ""
                )
            ]
        , case modell.svar of
            Just svar ->
                if List.isEmpty svar.kolonner || not (String.isEmpty svar.feil) then
                    text ""

                else
                    Html.div [ style "overflow-x" "auto" ]
                        [ table []
                            [ caption [] [ text "Resultat" ]
                            , thead [] [ tr [] (List.map (\navn -> th [ scope "col" ] [ text navn ]) svar.kolonner) ]
                            , tbody [] (List.map (\rad -> tr [] (List.map (\felt -> td [] [ text felt ]) rad)) svar.rader)
                            ]
                        ]

            Nothing ->
                text ""
        ]
