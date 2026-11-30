"use client";

import { ExerciseLibrary } from "@/features/fitness/exercise-library";

export default function IndependentExercisesPage() {
  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-2xl font-semibold text-[var(--text)]">Exercise library</h1>
        <p className="mt-1 text-sm text-[var(--text-secondary)]">Search exercises by muscle, equipment, and difficulty.</p>
      </div>
      <ExerciseLibrary memberView />
    </div>
  );
}
