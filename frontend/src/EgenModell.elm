port module EgenModell exposing (main)

import Browser
import Dict exposing (Dict)
import Html exposing (Html, a, button, code, div, h1, h2, input, label, main_, option, p, section, select, table, tbody, td, text, th, thead, tr)
import Html.Attributes as A
import Html.Events exposing (onClick, onInput)
import Rdf exposing (Ledd, Utsagn)
import SparqlResultat
import Toppfelt


type alias Fil =
    { filnavn : String, utsagn : List Utsagn }


port leserModell : (String -> msg) -> Sub msg


port modellFeil : (String -> msg) -> Sub msg


port modellLest : (Fil -> msg) -> Sub msg


type alias Ressurs =
    { id : String, navn : String, utsagn : List Utsagn }


type alias Graf =
    { filnavn : String
    , antall : Int
    , ressurser : Dict String Ressurs
    , sortert : List Ressurs
    , valgt : String
    }


type alias Modell =
    { graf : Maybe Graf, beskjed : String }


type Melding
    = Leser String
    | Feil String
    | Åpnet Fil
    | Velg String


main : Program () Modell Melding
main =
    Browser.element
        { init = \_ -> ( { graf = Nothing, beskjed = "" }, Cmd.none )
        , view = view
        , update = \melding modell -> ( update melding modell, Cmd.none )
        , subscriptions =
            \_ -> Sub.batch [ leserModell Leser, modellFeil Feil, modellLest Åpnet ]
        }


update : Melding -> Modell -> Modell
update melding modell =
    case melding of
        Leser filnavn ->
            { modell | beskjed = "Leser " ++ filnavn ++ " …" }

        Feil beskjed ->
            { modell | beskjed = beskjed }

        Åpnet fil ->
            { modell | graf = Just (lesGraf fil), beskjed = "" }

        Velg id ->
            { modell | graf = Maybe.map (\graf -> { graf | valgt = id }) modell.graf }


ressursId : Ledd -> String
ressursId ledd =
    if ledd.slag == "BlankNode" then
        "_:" ++ ledd.verdi

    else
        ledd.verdi


etikett : Utsagn -> Maybe ( Int, String )
etikett { predikat, objekt } =
    if
        objekt.slag
            == "Literal"
            && not (String.isEmpty (String.trim objekt.verdi))
            && List.member predikat.verdi
                [ "http://www.w3.org/2000/01/rdf-schema#label"
                , "http://www.w3.org/2004/02/skos/core#prefLabel"
                ]
    then
        let
            språk =
                objekt.språk |> Maybe.withDefault "" |> String.toLower |> String.split "-" |> List.head

            prioritet =
                if List.member språk [ Just "nb", Just "nn", Just "no" ] then
                    0

                else if språk == Just "" then
                    1

                else
                    2
        in
        Just ( prioritet, objekt.verdi )

    else
        Nothing


lesGraf : Fil -> Graf
lesGraf fil =
    let
        grupper utsagn =
            Dict.update (ressursId utsagn.subjekt)
                (Maybe.withDefault [] >> (::) utsagn >> Just)

        lagRessurs id utsagn =
            { id = id
            , navn = List.filterMap etikett utsagn |> List.minimum |> Maybe.map Tuple.second |> Maybe.withDefault id
            , utsagn = utsagn
            }

        ressurser =
            List.foldr grupper Dict.empty fil.utsagn |> Dict.map lagRessurs

        sortering ressurs =
            ( if String.startsWith "_:" ressurs.id then
                1

              else
                0
            , String.toLower ressurs.navn
            )

        sortert =
            Dict.values ressurser |> List.sortBy sortering
    in
    { filnavn = fil.filnavn
    , antall = List.length fil.utsagn
    , ressurser = ressurser
    , sortert = sortert
    , valgt = List.head sortert |> Maybe.map .id |> Maybe.withDefault ""
    }


view : Modell -> Html Melding
view modell =
    div []
        [ Toppfelt.view Toppfelt.Kompakt
        , main_ [ A.class "egen-modell" ]
            [ p [] [ a [ A.href "/" ] [ text "Tilbake til temaoversikten" ] ]
            , h1 [] [ text "Egen modell" ]
            , p [] [ text "Åpne en Turtle-fil (.ttl) for å utforske ressursene og egenskapene i modellen din. Filen leses lokalt i nettleseren." ]
            , div [ A.class "modellfilvalg" ]
                [ label [ A.for "modellfil" ] [ text "Velg Turtle-fil" ]
                , input [ A.type_ "file", A.id "modellfil", A.accept ".ttl,text/turtle" ] []
                ]
            , p [ A.class "modellstatus", A.attribute "role" "status" ] [ text modell.beskjed ]
            , Maybe.map visGraf modell.graf |> Maybe.withDefault (text "")
            ]
        ]


visGraf : Graf -> Html Melding
visGraf graf =
    let
        antall =
            Dict.size graf.ressurser

        visValg ressurs =
            option [ A.value ressurs.id, A.selected (ressurs.id == graf.valgt) ] [ text ressurs.navn ]
    in
    section [ A.class "modellinnhold" ]
        [ h2 [] [ text graf.filnavn ]
        , p [ A.attribute "role" "status" ]
            [ text
                (if antall == 0 then
                    "Filen inneholder ingen RDF-utsagn."

                 else
                    String.fromInt graf.antall
                        ++ " utsagn om "
                        ++ String.fromInt antall
                        ++ (if antall == 1 then
                                " ressurs."

                            else
                                " ressurser."
                           )
                )
            ]
        , case Dict.get graf.valgt graf.ressurser of
            Nothing ->
                text ""

            Just valgt ->
                div []
                    [ label [ A.for "modellressurs" ] [ text "Velg ressurs" ]
                    , select [ A.id "modellressurs", onInput Velg ] (List.map visValg graf.sortert)
                    , p [ A.class "ressurs-id" ] [ code [] [ text valgt.id ] ]
                    , table [ A.class "modellutsagn", A.attribute "aria-label" ("Utsagn om " ++ valgt.navn) ]
                        [ thead []
                            [ tr [] [ th [ A.scope "col" ] [ text "Egenskap" ], th [ A.scope "col" ] [ text "Verdi" ] ] ]
                        , tbody []
                            (List.map
                                (\{ predikat, objekt } ->
                                    tr [] [ td [] [ visLedd graf predikat ], td [] [ visLedd graf objekt ] ]
                                )
                                valgt.utsagn
                            )
                        ]
                    ]
        ]


visLedd : Graf -> Ledd -> Html Melding
visLedd graf ledd =
    case ( ledd.slag, Dict.get (ressursId ledd) graf.ressurser ) of
        ( "Literal", _ ) ->
            text (SparqlResultat.tilCelle ledd).tekst

        ( _, Just ressurs ) ->
            button [ A.type_ "button", A.class "ressurslenke", A.title ressurs.id, onClick (Velg ressurs.id) ]
                [ text ressurs.navn ]

        _ ->
            text (SparqlResultat.tilCelle ledd).tekst
