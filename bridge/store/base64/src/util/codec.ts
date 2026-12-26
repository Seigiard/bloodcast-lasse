export const encode = (text: string) => Buffer.from(text, "utf8").toString("base64");
export const decode = (text: string) => Buffer.from(text, "base64").toString("utf8");

export function isValid(input: string) {
  const text = input?.replace(/\s/g, "");
  if (!text || !/^[A-Za-z0-9+/_-]+={0,2}$/.test(text)) return false;
  if (text.includes("=") && text.length % 4 !== 0) return false;
  return text.replace(/=+$/, "").length % 4 !== 1;
}
