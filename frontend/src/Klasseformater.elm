module Klasseformater exposing (formater)

import Formatvalg exposing (Format)
import Klasse.Linkml
import Klasse.Modell
import Klasse.Skjema
import Rdf exposing (Graf)


formater : Graf -> String -> String -> List Format
formater graf iri turtle =
    let
        { rotnavn, klasser } =
            Klasse.Modell.klasser graf iri
    in
    [ Format "Turtle" (always turtle)
    , Format "OpenAPI" (\() -> Klasse.Skjema.openApi rotnavn klasser)
    , Format "LinkML" (\() -> Klasse.Linkml.kode iri rotnavn klasser)
    , Format "JSON Schema" (\() -> Klasse.Skjema.jsonSchema rotnavn klasser)
    ]
