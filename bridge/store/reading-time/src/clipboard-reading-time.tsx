import { Action, ActionPanel, Clipboard, List, getPreferenceValues } from "@raycast/api";
import { useEffect, useState } from "react";

const DEFAULT_WORDS_PER_MINUTE = 200;

export default function Command() {
  const { readingSpeed } = getPreferenceValues<{ readingSpeed: string }>();
  const wpm = getWpmPreference(readingSpeed);
  const [wordCount, setWordCount] = useState<number>();
  const [status, setStatus] = useState("Reading clipboard…");

  useEffect(() => {
    async function loadClipboard() {
      try {
        const text = await Clipboard.readText();
        const count = countWords((text ?? "").trim());
        if (count) setWordCount(count);
        else setStatus("Copy some text first.");
      } catch {
        setStatus("Couldn’t read the clipboard.");
      }
    }
    void loadClipboard();
  }, []);

  const results = wordCount ? [
    [formatMinRead(wordCount, wpm), `Reading time at ${wpm} words per minute`],
    [String(wordCount), "Word count"],
  ] : [];

  return (
    <List filtering={false}>
      <List.EmptyView title={status} />
      {results.map(([value, label]) => (
        <List.Item
          key={label}
          title={value}
          subtitle={label}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard content={value} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}

function getWpmPreference(value?: string): number {
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed < 1) return DEFAULT_WORDS_PER_MINUTE;
  return Math.round(parsed);
}

function countWords(input: string): number {
  if (!input) return 0;
  return input.split(/\s+/).filter(Boolean).length;
}

function formatMinRead(wordCount: number, wpm: number): string {
  if (wordCount <= 0) return "0 sec read";

  const totalSeconds = Math.ceil((wordCount / wpm) * 60);

  if (totalSeconds < 60) {
    return `${totalSeconds} sec read`;
  }

  const minutes = Math.floor(totalSeconds / 60);
  const seconds = totalSeconds % 60;

  if (seconds === 0) {
    return `${minutes} min read`;
  }

  return `${minutes} min ${seconds} sec read`;
}
