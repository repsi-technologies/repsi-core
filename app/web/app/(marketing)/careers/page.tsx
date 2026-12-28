"use client";

import { useState, useEffect, useMemo } from "react";
import Link from "next/link";
import {
  Briefcase,
  MapPin,
  Clock,
  ArrowRight,
  Heart,
  Zap,
  Shield,
  Coffee,
} from "lucide-react";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { FadeIn } from "@/components/ui/fade-in";
import { getStoredJobs, JobPosting } from "@/lib/content-growth-store";

const DEPARTMENTS = ["All Roles", "Engineering", "Product", "Marketing", "Customer Success", "Sales & Growth"];

export default function CareersPage() {
  const [jobs, setJobs] = useState<JobPosting[]>([]);
  const [selectedDept, setSelectedDept] = useState("All Roles");

  useEffect(() => {
    const list = getStoredJobs().filter((j) => j.status === "published");
    setJobs(list);
  }, []);

  const filteredJobs = useMemo(() => {
    if (selectedDept === "All Roles") return jobs;
    return jobs.filter((j) => j.department.toLowerCase() === selectedDept.toLowerCase());
  }, [jobs, selectedDept]);

  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] font-sans antialiased flex flex-col">
      <MarketingNav />

      {/* Hero Section */}
      <section className="relative pt-32 pb-20 px-4 sm:px-6 lg:px-8 overflow-hidden border-b border-[var(--border)]">

        <div className="max-w-4xl mx-auto text-center space-y-5">
          <FadeIn>
            <h1 className="text-4xl sm:text-5xl lg:text-6xl font-bold text-[var(--text)] leading-tight">
              Build the Operating System for the <span>Fitness Industry</span>
            </h1>
            <p className="text-base sm:text-lg text-[var(--text-secondary)] max-w-2xl mx-auto pt-2">
              Help gyms, pools, yoga studios and trainers across India run their day with less paperwork.
            </p>
          </FadeIn>
        </div>
      </section>

      {/* Culture & Perks Grid */}
      <section className="py-16 px-4 sm:px-6 lg:px-8 max-w-6xl mx-auto w-full space-y-12">
        <div className="text-center space-y-2">
          <h2 className="text-2xl sm:text-3xl font-bold text-[var(--text)]">Why Join Repsi?</h2>
          <p className="text-sm text-[var(--text-secondary)]">We care about autonomy, craftsmanship, speed, and real-world impact.</p>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
          <div className="p-6 rounded-2xl border border-[var(--border)] bg-[var(--surface)] space-y-3">
            <div className="w-10 h-10 rounded-xl bg-[var(--primary-soft)] border border-transparent flex items-center justify-center text-[var(--primary-dark)]">
              <Zap className="w-5 h-5" />
            </div>
            <h3 className="text-base font-bold text-[var(--text)]">High Ownership</h3>
            <p className="text-xs text-[var(--text-secondary)] leading-relaxed">
              No endless bureaucracy. Ship meaningful product features directly to gym and studio owners and trainers every week.
            </p>
          </div>

          <div className="p-6 rounded-2xl border border-[var(--border)] bg-[var(--surface)] space-y-3">
            <div className="w-10 h-10 rounded-xl bg-[var(--primary-soft)] border border-transparent flex items-center justify-center text-[var(--primary-dark)]">
              <Heart className="w-5 h-5" />
            </div>
            <h3 className="text-base font-bold text-[var(--text)]">Health & Wellness</h3>
            <p className="text-xs text-[var(--text-secondary)] leading-relaxed">
              Full gym & fitness membership reimbursements at any partner club plus top-tier medical coverage.
            </p>
          </div>

          <div className="p-6 rounded-2xl border border-[var(--border)] bg-[var(--surface)] space-y-3">
            <div className="w-10 h-10 rounded-xl bg-[var(--primary-soft)] border border-transparent flex items-center justify-center text-[var(--primary-dark)]">
              <Shield className="w-5 h-5" />
            </div>
            <h3 className="text-base font-bold text-[var(--text)]">Competitive ESOPs</h3>
            <p className="text-xs text-[var(--text-secondary)] leading-relaxed">
              We reward early contributors with generous equity packages so you grow alongside Repsi’s valuation.
            </p>
          </div>

          <div className="p-6 rounded-2xl border border-[var(--border)] bg-[var(--surface)] space-y-3">
            <div className="w-10 h-10 rounded-xl bg-[var(--primary-soft)] border border-transparent flex items-center justify-center text-[var(--primary-dark)]">
              <Coffee className="w-5 h-5" />
            </div>
            <h3 className="text-base font-bold text-[var(--text)]">Modern Tech Stack</h3>
            <p className="text-xs text-[var(--text-secondary)] leading-relaxed">
              FastAPI, Next.js 15, PostgreSQL, Redis, and high-frequency WebSocket sync engines for seamless operations.
            </p>
          </div>
        </div>
      </section>

      {/* Open Positions Section */}
      <section className="py-12 px-4 sm:px-6 lg:px-8 max-w-6xl mx-auto w-full space-y-8 flex-1" id="openings">
        <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 border-b border-[var(--border)] pb-4">
          <div>
            <h2 className="text-2xl font-bold text-[var(--text)] flex items-center gap-2">
              <Briefcase className="w-5 h-5 text-[var(--primary-dark)]" />
              <span>Open Roles ({filteredJobs.length})</span>
            </h2>
            <p className="text-xs text-[var(--text-secondary)] mt-1">Explore current opportunities across engineering, marketing, and success.</p>
          </div>

          {/* Department Filter */}
          <div className="flex items-center flex-wrap gap-2">
            {DEPARTMENTS.map((dept) => {
              const active = selectedDept.toLowerCase() === dept.toLowerCase();
              return (
                <button
                  key={dept}
                  onClick={() => setSelectedDept(dept)}
                  className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition-all cursor-pointer ${
                    active
                      ? "bg-[var(--primary)] text-[var(--primary-foreground)]"
                      : "bg-[var(--surface)] text-[var(--text-secondary)] border border-[var(--border)] hover:bg-[var(--teal-soft)] hover:text-[var(--text)]"
                  }`}
                >
                  {dept}
                </button>
              );
            })}
          </div>
        </div>

        {/* Jobs List */}
        {filteredJobs.length === 0 ? (
          <div className="text-center py-16 bg-[var(--surface)] rounded-2xl border border-[var(--border)] p-8">
            <p className="text-[var(--text-secondary)] text-sm">No open positions currently listed in this department.</p>
            <p className="text-xs text-[var(--text)]0 mt-1">Send your resume to <span className="text-[var(--primary-dark)]">careers@repsi.app</span> for general consideration.</p>
          </div>
        ) : (
          <div className="space-y-4">
            {filteredJobs.map((job) => (
              <Link
                key={job.id}
                href={`/careers/${job.slug}`}
                className="group p-6 sm:p-7 rounded-2xl border border-[var(--border)] bg-[var(--surface)] hover:bg-[var(--teal-soft)] hover:border-transparent transition-all duration-200 flex flex-col sm:flex-row sm:items-center justify-between gap-6 hover:shadow-[var(--primary)]/5"
              >
                <div className="space-y-2 max-w-2xl">
                  <div className="flex items-center gap-3">
                    <span className="px-2.5 py-0.5 rounded bg-[var(--primary-soft)] text-[var(--primary-dark)] text-xs font-bold uppercase">
                      {job.department}
                    </span>
                    <span className="text-xs text-[var(--text)]0 font-medium">
                      {job.employmentType}
                    </span>
                  </div>

                  <h3 className="text-lg sm:text-xl font-bold text-[var(--text)] group-hover:text-[var(--primary-dark)] transition-colors">
                    {job.title}
                  </h3>

                  <p className="text-sm sm:text-sm text-[var(--text-secondary)] line-clamp-2">
                    {job.description}
                  </p>

                  <div className="flex items-center flex-wrap gap-4 pt-1 text-xs text-[var(--text-secondary)]">
                    <span className="flex items-center gap-1">
                      <MapPin className="w-3.5 h-3.5 text-[var(--text)]0" />
                      {job.location}
                    </span>
                    <span>•</span>
                    <span className="flex items-center gap-1">
                      <Clock className="w-3.5 h-3.5 text-[var(--text)]0" />
                      {job.experience}
                    </span>
                    {job.salaryRange && (
                      <>
                        <span>•</span>
                        <span className="text-[var(--primary-dark)] font-medium">{job.salaryRange}</span>
                      </>
                    )}
                  </div>
                </div>

                <div className="shrink-0 flex sm:flex-col items-center sm:items-end justify-between gap-2 border-t sm:border-t-0 pt-4 sm:pt-0 border-[var(--border)]">
                  <span className="inline-flex items-center gap-1.5 px-4 py-2 rounded-lg bg-[var(--primary)] group-hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] text-xs font-bold transition-all">
                    <span>View Role</span>
                    <ArrowRight className="w-3.5 h-3.5 group-hover:translate-x-1 transition-transform" />
                  </span>
                  <span className="text-xs text-[var(--text)]0">Posted {job.publishDate}</span>
                </div>
              </Link>
            ))}
          </div>
        )}
      </section>

      <MarketingFooter />
    </div>
  );
}
