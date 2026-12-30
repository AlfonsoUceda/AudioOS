import { ArrowDown, ArrowUp, CircleAlert, X } from "lucide-react";
import {
  type ButtonHTMLAttributes,
  type FormEvent,
  type ReactNode,
  useEffect,
  useRef,
  useState,
} from "react";

export const ErrorNote = ({ error }: { error: Error | null }) =>
  error && (
    <p className="error" role="alert">
      <CircleAlert size={15} aria-hidden="true" />
      {error.message}
    </p>
  );

interface IconButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  /** What the button does. Shown on hover, and read aloud. */
  label: string;
  children: ReactNode;
}

export const IconButton = ({ label, children, ...props }: IconButtonProps) => (
  <button type="button" className="quiet icon" aria-label={label} title={label} {...props}>
    {children}
  </button>
);

/** Opens over the page while it is mounted. The browser keeps the focus inside, and closes it with Escape. */
export function Dialog({
  title,
  onClose,
  wide = false,
  children,
}: {
  title: string;
  onClose: () => void;
  wide?: boolean;
  children: ReactNode;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const element = dialog.current;
    element?.showModal();
    return () => element?.close();
  }, []);

  return (
    <dialog ref={dialog} className={wide ? "wide" : undefined} aria-label={title} onCancel={onClose}>
      <div className="dialog-head">
        <h2>{title}</h2>
        <IconButton label="Close" onClick={onClose}>
          <X size={18} />
        </IconButton>
      </div>
      {children}
    </dialog>
  );
}

export const excerpt = (text: string) => `“${text.length > 60 ? `${text.slice(0, 60).trimEnd()}…` : text}”`;

interface NameFormProps {
  label: string;
  action: string;
  placeholder?: string;
  primary?: boolean;
  pending: boolean;
  error: Error | null;
  onSubmit: (name: string) => Promise<unknown>;
  children?: ReactNode;
}

/** A one-field form that clears itself once the name is accepted. */
export function NameForm({
  label,
  action,
  placeholder,
  primary = false,
  pending,
  error,
  onSubmit,
  children,
}: NameFormProps) {
  const [name, setName] = useState("");

  const submit = (event: FormEvent) => {
    event.preventDefault();
    onSubmit(name).then(
      () => setName(""),
      () => {}, // Shown through the error prop.
    );
  };

  return (
    <form className="name-form" onSubmit={submit}>
      <label>
        <span>{label}</span>
        <input
          value={name}
          placeholder={placeholder}
          onChange={(event) => setName(event.target.value)}
          autoComplete="off"
          required
          maxLength={200}
        />
      </label>
      {children}
      <button type="submit" className={primary ? "primary" : undefined} disabled={pending}>
        {action}
      </button>
      <ErrorNote error={error} />
    </form>
  );
}

interface MoveButtonsProps<Destination> {
  up: Destination | null;
  down: Destination | null;
  disabled: boolean;
  onMove: (destination: Destination) => void;
}

export function MoveButtons<Destination>({ up, down, disabled, onMove }: MoveButtonsProps<Destination>) {
  return (
    <span className="move">
      <IconButton
        label="Move up"
        disabled={disabled || up === null}
        onClick={() => up !== null && onMove(up)}
      >
        <ArrowUp size={16} />
      </IconButton>
      <IconButton
        label="Move down"
        disabled={disabled || down === null}
        onClick={() => down !== null && onMove(down)}
      >
        <ArrowDown size={16} />
      </IconButton>
    </span>
  );
}

/** A value to take elsewhere, such as a link. It can also be selected by hand. */
export function CopyField({ label, value }: { label: string; value: string }) {
  const [copied, setCopied] = useState<string | null>(null);

  return (
    <div className="copy-field">
      <label>
        <span>{label}</span>
        <input readOnly value={value} onFocus={(event) => event.target.select()} />
      </label>
      <button
        type="button"
        onClick={() =>
          navigator.clipboard.writeText(value).then(
            () => setCopied(value),
            () => {}, // Not allowed by the browser. The text can still be selected.
          )
        }
      >
        {copied === value ? "Copied" : "Copy"}
      </button>
    </div>
  );
}

interface ConfirmButtonProps {
  action: string;
  subject: string;
  disabled: boolean;
  onConfirm: () => void;
}

/** Asks once more before something that cannot be undone. */
export function ConfirmButton({ action, subject, disabled, onConfirm }: ConfirmButtonProps) {
  const [asking, setAsking] = useState(false);
  if (!asking) {
    return (
      <button
        type="button"
        className="quiet"
        aria-label={`${action} ${subject}`}
        onClick={() => setAsking(true)}
      >
        {action}
      </button>
    );
  }
  return (
    <>
      <button type="button" disabled={disabled} onClick={onConfirm}>
        {action} {subject}
      </button>
      <button type="button" className="quiet" onClick={() => setAsking(false)}>
        Keep it
      </button>
    </>
  );
}
