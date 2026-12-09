module Klasseformater exposing (formater)

import Formatvalg exposing (Format)
import Klasse.Linkml
import Klasse.Modell
import Klasse.Skjema
import Rdf exposing (Graf, kort)


formater : Graf -> String -> String -> List Format
formater graf iri turtle =
    let
        klasser =
            Klasse.Modell.klasser graf iri
    in
    [ Format "Turtle" (always turtle)
    , Format "OpenAPI" (\() -> Klasse.Skjema.openApi (kort iri) klasser)
    , Format "LinkML" (\() -> Klasse.Linkml.kode iri klasser)
    , Format "JSON Schema" (\() -> Klasse.Skjema.jsonSchema (kort iri) klasser)
    ]
