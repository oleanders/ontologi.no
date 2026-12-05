import { Parser } from "n3";

const turtle = await Bun.file("ontologi.ttl").text();
const ledd = ({ termType, value, language, datatype }) => ({
  slag: termType,
  verdi: value,
  språk: language || null,
  datatype: datatype?.value ?? null,
});
const utsagn = new Parser({ format: "Turtle" }).parse(turtle).map(
  ({ subject, predicate, object }) => ({
    subjekt: ledd(subject),
    predikat: ledd(predicate),
    objekt: ledd(object),
  })
);
const data = JSON.stringify(utsagn).replaceAll("<", "\\u003c");

await Bun.write("dist/begrep/person.html", `<!doctype html>
<html lang="nb">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Person | Min ontologi</title>
</head>
<body>
<div id="app">
<main>
<h1>Person</h1>
<p>Visningen trenger JavaScript. Du kan fortsatt <a href="/begrep/person.ttl">laste ned Turtle</a>.</p>
</main>
</div>
<script src="/elm.js"></script>
<script>if (window.Elm) Elm.Main.init({node: document.getElementById("app"), flags: ${data}});</script>
</body>
</html>
`);

// Snarvei: publiser hele ontologien så lenge Person er eneste begrep.
await Bun.write("dist/begrep/person.ttl", turtle);
