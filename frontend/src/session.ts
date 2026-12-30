import { create } from "zustand";

const KEY = "audioos.token";

interface Session {
  token: string | null;
  signIn: (token: string) => void;
  signOut: () => void;
}

// Kept for this browser tab only.
export const useSession = create<Session>((set) => ({
  token: sessionStorage.getItem(KEY),
  signIn: (token) => {
    sessionStorage.setItem(KEY, token);
    set({ token });
  },
  signOut: () => {
    sessionStorage.removeItem(KEY);
    set({ token: null });
  },
}));
