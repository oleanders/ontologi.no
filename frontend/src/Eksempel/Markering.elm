module Eksempel.Markering exposing (Format(..), kode)

import Eksempel.Data exposing (Felt, Node)
import Rdf exposing (begrep, kort, xsd)


type Format
    = Html
    | Microdata
    | Rdfa


escape : String -> String
escape =
    String.replace "&" "&amp;"
        >> String.replace "<" "&lt;"
        >> String.replace ">" "&gt;"
        >> String.replace "\"" "&quot;"


attributt : String -> String -> String
attributt navn verdi =
    " " ++ navn ++ "=\"" ++ escape verdi ++ "\""


kode : Format -> (String -> String) -> List Node -> String
kode format navn noder =
    let
        seksjon node =
            let
                attributter =
                    case format of
                        Html ->
                            ""

                        Microdata ->
                            " itemscope" ++ attributt "itemtype" (String.join " " node.typer) ++ attributt "itemid" node.id

                        Rdfa ->
                            attributt "vocab" begrep ++ attributt "about" node.id ++ attributt "typeof" (String.join " " (List.map kort node.typer))

                tittel =
                    node.typer |> List.map (navn >> escape) |> String.join ", "

                rad felt =
                    "  <p>" ++ escape (navn felt.iri) ++ ": " ++ feltkode format felt ++ "</p>"
            in
            String.join "\n" ([ "<section" ++ attributter ++ ">", "  <h2>" ++ tittel ++ "</h2>" ] ++ List.map rad node.felter ++ [ "</section>" ])
    in
    List.map seksjon noder |> String.join "\n\n"


feltkode : Format -> Felt -> String
feltkode format { iri, objekt } =
    let
        felt =
            case format of
                Html ->
                    ""

                Microdata ->
                    attributt "itemprop" (kort iri)

                Rdfa ->
                    attributt "property" (kort iri)

        element tagg attributter =
            "<" ++ tagg ++ felt ++ attributter ++ ">" ++ escape objekt.verdi ++ "</" ++ tagg ++ ">"

        datatype uri =
            if String.startsWith xsd uri then
                "xsd:" ++ String.dropLeft (String.length xsd) uri

            else
                uri

        språk =
            Maybe.map (attributt "lang") objekt.språk |> Maybe.withDefault ""

        rdfType =
            case ( objekt.språk, objekt.datatype ) of
                ( Nothing, Just uri ) ->
                    attributt "datatype" (datatype uri)

                _ ->
                    ""
    in
    if objekt.slag == "NamedNode" then
        element "a" (attributt "href" objekt.verdi)

    else if format == Microdata && objekt.datatype == Just (xsd ++ "date") then
        element "time" (attributt "datetime" objekt.verdi)

    else if format == Rdfa then
        element "span" (språk ++ rdfType ++ attributt "content" objekt.verdi)

    else
        element "span" språk
