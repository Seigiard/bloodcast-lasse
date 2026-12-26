import { showHUD } from "@raycast/api";
import { randomInt } from "node:crypto";

export default async function Command() {
  const flip = randomInt(2) ? "Heads" : "Tails";
  await showHUD(`🪙 ${flip}!`);
}
