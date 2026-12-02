"use client";

import Image from "next/image";
import { motion, useReducedMotion } from "framer-motion";
import { Star } from "lucide-react";
import { REVIEWS, type Review } from "@/lib/reviews";

const EASE = [0.22, 1, 0.36, 1] as const;

function Stars({ rating }: { rating: number }) {
  return (
    <div className="flex gap-0.5" aria-label={`${rating} out of 5 stars`}>
      {Array.from({ length: 5 }, (_, i) => (
        <Star key={i} className={`w-4 h-4 ${i < rating ? "fill-[#F5A524] text-[#F5A524]" : "text-[#E7E4DE]"}`} aria-hidden />
      ))}
    </div>
  );
}

function ReviewCard({ review }: { review: Review }) {
  const initials = review.name
    .split(/\s+/)
    .map((part) => part[0])
    .join("")
    .slice(0, 2)
    .toUpperCase();
  return (
    <figure className="h-full rounded-[24px] bg-white border border-[#E7E4DE] p-6 flex flex-col gap-4 shadow-xs hover:shadow-lg hover:-translate-y-1 transition-[box-shadow,transform] duration-300">
      <Stars rating={review.rating} />
      <blockquote className="text-[15px] leading-relaxed text-[#191919] flex-1">&ldquo;{review.quote}&rdquo;</blockquote>
      <figcaption className="flex items-center gap-3 pt-3 border-t border-[#F0EDE7]">
        {review.photo ? (
          <Image src={review.photo} alt="" width={40} height={40} className="w-10 h-10 rounded-full object-cover" />
        ) : (
          <span className="w-10 h-10 rounded-full bg-[#FDF1EB] text-[#E25822] text-sm font-bold flex items-center justify-center" aria-hidden>
            {initials}
          </span>
        )}
        <div className="min-w-0">
          <div className="text-sm font-semibold text-[#191919] truncate">{review.name}</div>
          <div className="text-xs text-[#62666D] truncate">
            {[review.role, review.org, review.city].filter(Boolean).join(" · ")}
          </div>
        </div>
      </figcaption>
    </figure>
  );
}

/** Real customer reviews from lib/reviews.ts. Renders nothing until at least one review is added. */
export function ReviewsSection() {
  const reduce = useReducedMotion();
  if (REVIEWS.length === 0) return null;

  const average = REVIEWS.reduce((sum, r) => sum + r.rating, 0) / REVIEWS.length;

  return (
    <section id="reviews" className="w-full bg-[#FAF9F6] py-20 sm:py-28 border-b border-[#E7E4DE]">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10">
        <motion.div
          initial={reduce ? false : { opacity: 0, y: 16 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.7, ease: EASE }}
          className="text-center max-w-2xl mx-auto mb-12"
        >
          <h2 className="font-heading font-extrabold text-3xl sm:text-4xl md:text-5xl text-[#191919] tracking-tight leading-[1.12]">
            Loved by the people who use it every day
          </h2>
          <p className="mt-3 text-base text-[#62666D] flex items-center justify-center gap-2">
            <Stars rating={Math.round(average)} />
            <span>
              {average.toFixed(1)} average from {REVIEWS.length} {REVIEWS.length === 1 ? "review" : "reviews"}
            </span>
          </p>
        </motion.div>

        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {REVIEWS.map((review, i) => (
            <motion.div
              key={`${review.name}-${i}`}
              initial={reduce ? false : { opacity: 0, y: 24 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.6, delay: (i % 3) * 0.08, ease: EASE }}
            >
              <ReviewCard review={review} />
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
