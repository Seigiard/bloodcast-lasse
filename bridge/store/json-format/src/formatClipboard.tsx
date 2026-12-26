import { Clipboard, getPreferenceValues, showToast, Toast } from "@raycast/api";
import { formatLikePrettier } from "./utils";

export default async function Command() {
  const { indent } = getPreferenceValues<{ indent: string }>();
  const indentUnit = indent === "tab" ? "\t" : " ".repeat(["4", "8"].includes(indent) ? Number(indent) : 2);
  const input = (await Clipboard.readText()) ?? "";
  let output: string;
  try {
    if (input.length > 1_000_000) throw new RangeError();
    JSON.parse(input);
    output = formatLikePrettier(input, indentUnit);
    if (output.length > 4_000_000) throw new RangeError();
  } catch (error) {
    const title = error instanceof RangeError ? "JSON is too large or deeply nested." : "Copy valid JSON first.";
    await showToast({ style: Toast.Style.Failure, title });
    return;
  }
  await Clipboard.copy(output);
}
