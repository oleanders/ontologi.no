module Main exposing (main)

import Browser
import Set exposing (Set)
import Html exposing (Html, a, h1, h2, li, main_, nav, p, text, ul)
import Html.Attributes exposing (href)


type alias Ledd =
    { slag : String
    , verdi : String
    , språk : Maybe String
    , datatype : Maybe String
    }


type alias Utsagn =
    { subjekt : Ledd
    , predikat : Ledd
    , objekt : Ledd
    }


type alias Sidelenke =
    { iri : String
    , sti : String
    , erEmne : Bool
    }


type alias Side =
    { iri : String
    , turtleSti : String
    , sider : List Sidelenke
    , utsagn : List Utsagn
    }


main : Program Side Side Never
main =
    Browser.element
        { init = \side -> ( side, Cmd.none )
        , view = visBegrep
        , update = \melding _ -> never melding
        , subscriptions = \_ -> Sub.none
        }


rdfs : String
rdfs =
    "http://www.w3.org/2000/01/rdf-schema#"


lesNorsk : String -> String -> List Utsagn -> Maybe String
lesNorsk iri egenskap =
    List.filterMap
        (\{ subjekt, predikat, objekt } ->
            if subjekt.slag == "NamedNode"
                && subjekt.verdi == iri
                && predikat.verdi == egenskap
                && objekt.slag == "Literal"
                && objekt.språk == Just "nb"
            then
                Just objekt.verdi

            else
                Nothing
        )
        >> List.head


skos : String
skos =
    "http://www.w3.org/2004/02/skos/core#"


emneEgenskap : String
emneEgenskap =
    "http://purl.org/dc/terms/subject"


emneskjema : String
emneskjema =
    "https://ontologi.no/tema/emner"


visEmne : (String -> Html Never) -> (String -> List String) -> Set String -> String -> Html Never
visEmne lenke barn forfedre iri =
    let
        nyeForfedre =
            Set.insert iri forfedre

        under =
            barn iri |> List.filter (\id -> not (Set.member id nyeForfedre))
    in
    li []
        (lenke iri
            :: (if List.isEmpty under then
                    []

                else
                    [ ul [] (List.map (visEmne lenke barn nyeForfedre) under) ]
               )
        )


visBegrep : Side -> Html Never
visBegrep { iri, turtleSti, sider, utsagn } =
    let
        finnSide id =
            List.filter (\side -> side.iri == id) sider |> List.head

        erEmne id =
            finnSide id |> Maybe.map .erEmne |> Maybe.withDefault False

        navn id =
            Maybe.withDefault id
                (lesNorsk id
                    (if erEmne id then
                        skos ++ "prefLabel"

                     else
                        rdfs ++ "label"
                    )
                    utsagn
                )

        beskrivelse id =
            Maybe.withDefault ""
                (lesNorsk id
                    (if erEmne id then
                        skos ++ "definition"

                     else
                        rdfs ++ "comment"
                    )
                    utsagn
                )

        lenke id =
            case finnSide id of
                Just side ->
                    a [ href side.sti ] [ text (navn id) ]

                Nothing ->
                    text (navn id)

        innkommende predikat id =
            List.filterMap
                (\utsagnsrad ->
                    if utsagnsrad.predikat.verdi == predikat && utsagnsrad.objekt.verdi == id then
                        Just utsagnsrad.subjekt.verdi

                    else
                        Nothing
                )
                utsagn

        objekter predikat id =
            List.filterMap
                (\utsagnsrad ->
                    if utsagnsrad.subjekt.verdi == id && utsagnsrad.predikat.verdi == predikat && utsagnsrad.objekt.slag == "NamedNode" then
                        Just utsagnsrad.objekt.verdi

                    else
                        Nothing
                )
                utsagn

        utenEmne =
            List.filter (\side -> not side.erEmne && List.isEmpty (objekter emneEgenskap side.iri)) sider
                |> List.map .iri

        barn id =
            List.filter (\barnId -> finnSide barnId /= Nothing)
                (innkommende (skos ++ "broader") id ++ innkommende emneEgenskap id)

        meny =
            List.map (\id -> li [] [ lenke id ]) utenEmne
                ++ List.map (visEmne lenke barn Set.empty) (objekter (skos ++ "hasTopConcept") emneskjema)

        innhold =
            if erEmne iri then
                [ h2 [] [ text "Underemner og begreper" ]
                , ul [] (List.map (visEmne lenke barn (Set.singleton iri)) (List.filter ((/=) iri) (barn iri)))
                ]

            else
                [ h2 [] [ text "Egenskaper" ]
                , ul []
                    (List.map
                        (\id -> li [] [ text (navn id ++ ": " ++ beskrivelse id) ])
                        (innkommende (rdfs ++ "domain") iri)
                    )
                ]
    in
    main_ []
        ([ nav [] [ ul [] meny ]
         , h1 [] [ text (navn iri) ]
         , p [] [ text (beskrivelse iri) ]
         ]
            ++ innhold
            ++ [ p [] [ text ("IRI: " ++ iri) ]
               , p []
                    [ a [ href turtleSti ] [ text "Turtle for denne siden" ]
                    , text " · "
                    , a [ href "/ontologi.ttl" ] [ text "Hele ontologien i Turtle" ]
                    ]
               ]
        )
