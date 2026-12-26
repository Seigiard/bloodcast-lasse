import { Action, ActionPanel, List } from "@raycast/api";
import { useState } from "react";
import { fontToVScale, vScaleToFont } from "./converter";

function convertGrade(input: string) {
  const grade = input.toLowerCase().trim().split(/\s+(?:to|in)\s+/)[0];
  const vGrade = grade.replace(/^v(?:-?scale)?\s*/, "");
  const fontGrade = grade.replace(/^font\s*/, "");
  if (Object.hasOwn(vScaleToFont, vGrade)) return `V${vGrade} = Font ${vScaleToFont[vGrade]}`;
  if (Object.hasOwn(fontToVScale, fontGrade)) return `Font ${fontGrade} = ${fontToVScale[fontGrade]}`;
}

export default function Command() {
  const [text, setText] = useState("");
  const grades = text.trim() ? [text] : ["7a", "V5", "7b+", "V3"];

  return (
    <List searchBarPlaceholder="Enter a grade, such as 7a or V5" onSearchTextChange={setText}>
      <List.EmptyView title="Unknown grade" description="Try a V-scale or Fontainebleau grade." />
      {grades.map(convertGrade).map((conversion) => conversion && (
        <List.Item
          key={conversion}
          title={conversion}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard title="Copy Conversion" content={conversion} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
