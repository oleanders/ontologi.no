export const ledd = ({ termType, value, language, datatype }) => ({
  slag: termType,
  verdi: value,
  språk: language || null,
  datatype: datatype?.value ?? null,
});
