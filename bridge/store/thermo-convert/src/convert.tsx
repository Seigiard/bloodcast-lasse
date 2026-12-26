import { List, ActionPanel, Action, getPreferenceValues } from "@raycast/api";
import { useState } from "react";
import { convertTemperature, TEMPERATURE_UNITS, TemperatureUnit } from "./utils/convert";

const symbols: Record<string, TemperatureUnit> = {
  c: "celsius", f: "fahrenheit", k: "kelvin", r: "rankine", re: "reaumur", ré: "reaumur",
};

export default function Command() {
  const { defaultUnit } = getPreferenceValues<{ defaultUnit: TemperatureUnit }>();
  const [searchText, setSearchText] = useState("");
  const match = /^([+-]?(?:\d+(?:\.\d*)?|\.\d+))\s*°?(c|f|k|r|re|ré)?$/i.exec(searchText.trim());
  const unit = match?.[2] ? symbols[match[2].toLowerCase()] : defaultUnit;
  const fromUnit = Object.hasOwn(TEMPERATURE_UNITS, unit) ? unit : "celsius";
  const value = Number(match?.[1]);
  const results = Number.isFinite(value) ? convertTemperature(value, fromUnit) : [];

  return (
    <List
      searchBarPlaceholder={`Temperature in ${TEMPERATURE_UNITS[fromUnit].name}, or add a unit`}
      onSearchTextChange={setSearchText}
    >
      <List.EmptyView title="Enter a temperature" description="Try 25 C, 32 F, 273 K, 500 R or 20 Ré." />
      {results.filter((result) => Number.isFinite(result.value)).map((result) => (
        <List.Item
          key={result.key}
          title={result.formatted}
          subtitle={result.name}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard title="Copy Formatted Value" content={result.formatted} />
              <Action.CopyToClipboard title="Copy Number Only" content={result.value.toFixed(2)} />
              <Action.CopyToClipboard title="Copy Precise Value" content={result.value.toFixed(6)} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
