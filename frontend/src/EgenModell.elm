module EgenModell exposing (Ressurser, filfelt, filvalg, ressurser, visRessurser)

import Dict exposing (Dict)
import Html exposing (Html, a, button, code, div, h1, header, input, label, main_, option, p, select, table, tbody, td, text, th, thead, tr)
import Html.Attributes as A
import Html.Events exposing (onClick, onInput)
import Rdf exposing (Graf, Ledd, Utsagn)
import SparqlHefte
import SparqlResultat


filknapp : String -> Html msg
filknapp tittel =
    label [ A.class "filknapp" ]
        [ text tittel
        , input [ A.type_ "file", A.id "modellfil", A.accept ".ttl,text/turtle" ] []
        ]


status : String -> Html msg
status beskjed =
    p [ A.class "modellstatus", A.attribute "role" "status" ] [ text beskjed ]


filvalg : String -> Html msg
filvalg beskjed =
    main_ []
        [ p [] [ a [ A.href "/" ] [ text "Tilbake til temaoversikten" ] ]
        , h1 [] [ text "Åpne egen modell" ]
        , p [] [ text "Velg en Turtle-fil (.ttl) for å utforske temaer, begreper og relasjoner. Filen leses lokalt i denne fanen." ]
        , filknapp "Velg Turtle-fil"
        , status beskjed
        ]


filfelt : String -> String -> Html msg
filfelt filnavn beskjed =
    div [ A.class "modellfelt" ]
        [ div [ A.class "modellvalg" ]
            [ Html.strong [] [ text filnavn ]
            , filknapp "Bytt fil"
            , a [ A.id "lukk-modell", A.href "/" ] [ text "Bruk standardmodellen" ]
            ]
        , status beskjed
        ]



-- Filer med bare instanser kan utforskes uten klassedefinisjoner eller temaer.


type alias Ressurser =
    { antall : Int
    , perId : Dict String (List Utsagn)
    , sortert : List String
    , valgt : String
    }


ressursId : Ledd -> String
ressursId ledd =
    if ledd.slag == "BlankNode" then
        "_:" ++ ledd.verdi

    else
        ledd.verdi


ressurser : Graf -> Ressurser
ressurser graf =
    let
        grupper utsagn =
            Dict.update (ressursId utsagn.subjekt)
                (Maybe.withDefault [] >> (::) utsagn >> Just)

        perId =
            List.foldr grupper Dict.empty graf.utsagn

        sortering id =
            ( if String.startsWith "_:" id then
                1

              else
                0
            , String.toLower (Rdf.navn graf id)
            )

        sortert =
            Dict.keys perId |> List.sortBy sortering
    in
    { antall = List.length graf.utsagn
    , perId = perId
    , sortert = sortert
    , valgt = List.head sortert |> Maybe.withDefault ""
    }


visRessurser : msg -> (String -> msg) -> Graf -> Ressurser -> Html msg
visRessurser åpne velg graf data =
    let
        antall =
            Dict.size data.perId

        visValg id =
            option [ A.value id, A.selected (id == data.valgt) ] [ text (Rdf.navn graf id) ]

        visLedd ledd =
            let
                id =
                    ressursId ledd
            in
            if ledd.slag /= "Literal" && Dict.member id data.perId then
                button [ A.type_ "button", A.class "ressurslenke", A.title id, onClick (velg id) ]
                    [ text (Rdf.navn graf id) ]

            else
                text (SparqlResultat.tilCelle ledd).tekst

        visRad { predikat, objekt } =
            tr [] [ td [] [ visLedd predikat ], td [] [ visLedd objekt ] ]
    in
    main_ [ A.class "modellinnhold" ]
        [ header [ A.class "oversiktshode" ]
            [ h1 [] [ text "Ressurser" ], SparqlHefte.åpner åpne "SPARQL" ]
        , case Dict.get data.valgt data.perId of
            Nothing ->
                p [ A.attribute "role" "status" ] [ text "Filen inneholder ingen RDF-utsagn." ]

            Just utsagn ->
                div []
                    [ p [ A.attribute "role" "status" ]
                        [ text
                            (String.fromInt data.antall ++ " utsagn om " ++ String.fromInt antall
                                ++ (if antall == 1 then
                                        " ressurs."

                                    else
                                        " ressurser."
                                   )
                            )
                        ]
                    , label [ A.for "modellressurs" ] [ text "Velg ressurs" ]
                    , select [ A.id "modellressurs", onInput velg ] (List.map visValg data.sortert)
                    , p [ A.class "ressurs-id" ] [ code [] [ text data.valgt ] ]
                    , table [ A.class "modellutsagn", A.attribute "aria-label" ("Utsagn om " ++ Rdf.navn graf data.valgt) ]
                        [ thead []
                            [ tr [] [ th [ A.scope "col" ] [ text "Egenskap" ], th [ A.scope "col" ] [ text "Verdi" ] ] ]
                        , tbody [] (List.map visRad utsagn)
                        ]
                    ]
        ]
