import { createContext, useContext } from "react";

/** Whether the current user may change the open project. The API enforces this; the studio only hides controls. */
export const CanEdit = createContext(true);
export const useCanEdit = () => useContext(CanEdit);
