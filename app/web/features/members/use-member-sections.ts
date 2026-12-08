"use client";

import { useCallback, useEffect, useState } from "react";
import { BUILTIN_SECTIONS, repsiApi, type MemberSection } from "@/lib/api";

/**
 * The gym's member sections (built-ins plus the ones the owner created), for pickers, filters
 * and labels. Shows the built-ins until the list loads, and keeps them if it can't load.
 */
export function useMemberSections(includeArchived = false) {
  const [sections, setSections] = useState<MemberSection[]>(BUILTIN_SECTIONS);
  const [loading, setLoading] = useState(true);

  const reload = useCallback(async () => {
    try {
      setSections(await repsiApi.getMemberSections(includeArchived));
    } catch {
      /* keep the built-ins */
    } finally {
      setLoading(false);
    }
  }, [includeArchived]);

  useEffect(() => {
    void reload();
  }, [reload]);

  return { sections, loading, reload };
}
