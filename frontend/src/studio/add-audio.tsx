import { type FormEvent, useState } from "react";
import { useAddAudio } from "../api/queries.ts";
import type { Track } from "../api/types.ts";
import { Dialog, ErrorNote } from "../components.tsx";

interface Props {
  projectId: string;
  workspaceId: string;
  track: Track;
  onClose: () => void;
}

/** Adds music, a sound or a recording at the end of a track. */
export function AddAudio({ projectId, workspaceId, track, onClose }: Props) {
  const add = useAddAudio(projectId, workspaceId, track.id);
  const [file, setFile] = useState<File | null>(null);
  const [name, setName] = useState("");
  const [terms, setTerms] = useState("");

  const submit = (event: FormEvent) => {
    event.preventDefault();
    if (file) add.mutate({ file, name, terms }, { onSuccess: onClose });
  };

  return (
    <Dialog title={`Add audio to ${track.name}`} onClose={onClose}>
      <form className="stack" onSubmit={submit}>
        <label>
          <span>File</span>
          <input
            type="file"
            accept="audio/*,.wav,.mp3,.flac,.ogg,.m4a"
            required
            onChange={(event) => {
              const chosen = event.target.files?.[0] ?? null;
              setFile(chosen);
              if (chosen) setName(chosen.name.replace(/\.[^.]+$/, ""));
            }}
          />
        </label>
        <p className="muted">WAV, MP3, FLAC, OGG or M4A, up to 200 MB and one hour.</p>
        <label>
          <span>Name</span>
          <input
            value={name}
            maxLength={200}
            required
            autoComplete="off"
            onChange={(event) => setName(event.target.value)}
          />
        </label>
        <label>
          <span>Licence or source (optional)</span>
          <input
            value={terms}
            maxLength={500}
            autoComplete="off"
            placeholder="Such as Artlist, client account"
            onChange={(event) => setTerms(event.target.value)}
          />
        </label>
        <button type="submit" className="primary" disabled={!file || add.isPending}>
          {add.isPending ? "Uploading" : "Add audio"}
        </button>
        <ErrorNote error={add.error} />
      </form>
    </Dialog>
  );
}
