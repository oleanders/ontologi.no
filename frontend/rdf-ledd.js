export const ledd = ({ termType, value, language, datatype }) => ({
  slag: termType,
  verdi: value,
  språk: language || null,
  datatype: datatype?.value ?? null,
});

export const utsagnFraTrippel = ({ subject, predicate, object }) => ({
  subjekt: ledd(subject),
  predikat: ledd(predicate),
  objekt: ledd(object),
});
