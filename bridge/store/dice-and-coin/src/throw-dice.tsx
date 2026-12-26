import { showHUD } from "@raycast/api";
import { randomInt } from "node:crypto";

export default async function Command() {
  const result = randomInt(1, 7);
  await showHUD(`🎲 ${result}`);
}
