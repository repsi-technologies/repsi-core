"use client";

import { useState } from "react";
import Link from "next/link";
import {
  MoreHorizontal,
  ArrowUpDown,
  ArrowUp,
  ArrowDown,
  Eye,
  Edit,
  RefreshCcw,
  Ban,
  Trash2,
} from "lucide-react";
import { PaymentBadge } from "@/features/members/payment-badge";
import { Badge } from "@/components/ui/badge";
import { sectionLabel } from "@/lib/api";
import { useMemberSections } from "@/features/members/use-member-sections";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { usePathname } from "next/navigation";
import { getWorkspaceFromPath } from "@/lib/workspace";
import { Button } from "@/components/ui/button";
import { EmptyState } from "@/components/ui/empty-state";
import {
  cn,
  formatDate,
  formatCurrency,
  getInitials,
} from "@/lib/utils";
import type { Member, MemberStatus, SortDirection } from "@/types";
import { Users } from "lucide-react";
import { useTranslation, richText } from "@/lib/i18n";

// ─── Status Badge Mapping ─────────────────────────────────────────────────────

const statusBadgeVariant: Record<
  MemberStatus,
  "active" | "expiring" | "expired" | "frozen" | "cancelled" | "outline"
> = {
  active: "active",
  inactive: "expired",
  suspended: "cancelled",
  archived: "outline",
  expiring: "expiring",
  expired: "expired",
  frozen: "frozen",
  cancelled: "cancelled",
};

const statusLabel: Record<MemberStatus, string> = {
  active: "Active",
  inactive: "Inactive",
  suspended: "Suspended",
  archived: "Archived",
  expiring: "Expiring",
  expired: "Expired",
  frozen: "Frozen",
  cancelled: "Cancelled",
};

/** Columns the API can sort by, keyed by table column id. */
const SERVER_SORT_COLUMNS: Record<string, string> = {
  name: "first_name",
  status: "status",
  joined: "joined_date",
};

export interface ServerSort {
  column: string;
  direction: SortDirection;
}

// ─── Sort Icon ────────────────────────────────────────────────────────────────

function SortIcon({
  column,
  activeColumn,
  direction,
}: {
  column: string;
  activeColumn: string;
  direction: SortDirection;
}) {
  if (column !== activeColumn)
    return <ArrowUpDown className="h-3.5 w-3.5 text-[var(--text-muted)] opacity-40" />;
  return direction === "asc" ? (
    <ArrowUp className="h-3.5 w-3.5 text-[var(--primary)]" />
  ) : (
    <ArrowDown className="h-3.5 w-3.5 text-[var(--primary)]" />
  );
}

// ─── Column Header ────────────────────────────────────────────────────────────

function ColHeader({
  label,
  column,
  activeColumn,
  direction,
  onSort,
  className,
}: {
  label: string;
  column: string;
  activeColumn: string;
  direction: SortDirection;
  onSort: (col: string) => void;
  className?: string;
}) {
  return (
    <th className={cn("px-4 py-3 text-left", className)}>
      <button
        onClick={() => onSort(column)}
        className="flex items-center gap-1.5 text-xs font-medium text-[var(--text-muted)] uppercase tracking-wider hover:text-[var(--text-secondary)] transition-colors group"
      >
        {label}
        <SortIcon column={column} activeColumn={activeColumn} direction={direction} />
      </button>
    </th>
  );
}

// ─── Row Actions ──────────────────────────────────────────────────────────────

function RowActions({
  member,
  onDelete,
}: {
  member: Member;
  onDelete?: (id: string, name: string) => void;
}) {
  const { t } = useTranslation();
  const pathname = usePathname();
  const workspace = getWorkspaceFromPath(pathname);

  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <Button
          variant="ghost"
          size="icon-sm"
          className="opacity-0 group-hover/row:opacity-100 transition-opacity cursor-pointer"
          aria-label={t("members.actions_for_name", undefined, { name: member.name })}
        >
          <MoreHorizontal className="h-4 w-4" />
        </Button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="w-52">
        <DropdownMenuLabel>{t("members.member_actions")}</DropdownMenuLabel>
        <DropdownMenuSeparator />
        <DropdownMenuItem asChild>
          <Link href={`/${workspace}/members/${member.id}`} className="cursor-pointer">
            {richText(t("members.eyeview_profile"), { eye: <Eye className="mr-2 h-4 w-4" /> })}</Link>
        </DropdownMenuItem>
        <DropdownMenuItem asChild>
          <Link href={`/${workspace}/members/${member.id}`} className="cursor-pointer">
            {richText(t("members.editedit_member"), { edit: <Edit className="mr-2 h-4 w-4" /> })}</Link>
        </DropdownMenuItem>
        <DropdownMenuItem asChild>
          <Link href={`/${workspace}/members/${member.id}?tab=membership`} className="cursor-pointer">
            {richText(t("members.refreshccwrenew_membership"), { refreshccw: <RefreshCcw className="mr-2 h-4 w-4" /> })}</Link>
        </DropdownMenuItem>
        <DropdownMenuSeparator />
        <DropdownMenuItem
          className="text-rose-600 dark:text-rose-400 focus:bg-rose-50 dark:focus:bg-rose-950/40 focus:text-rose-700 cursor-pointer"
          onClick={() => onDelete?.(member.id, member.name)}
        >
          {richText(t("members.trash2delete_member_user"), { trash2: <Trash2 className="mr-2 h-4 w-4 text-rose-600 dark:text-rose-400" /> })}</DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

// ─── Members Table ────────────────────────────────────────────────────────────

interface MembersTableProps {
  members: Member[];
  onAddMember: () => void;
  onImportCsv?: () => void;
  onDeleteMember?: (id: string, name: string) => void;
  /** When provided, sorting is delegated to the server and rows are rendered in the given order. */
  serverSort?: ServerSort;
  onServerSortChange?: (sort: ServerSort) => void;
  footer?: React.ReactNode;
}

export function MembersTable({ members, onAddMember, onImportCsv, onDeleteMember, serverSort, onServerSortChange, footer }: MembersTableProps) {
  const { t } = useTranslation();
  const { sections } = useMemberSections();
  const pathname = usePathname();
  const workspace = getWorkspaceFromPath(pathname);
  const [localSortColumn, setSortColumn] = useState("name");
  const [localSortDirection, setSortDirection] = useState<SortDirection>("asc");
  const serverColumnId = serverSort
    ? Object.keys(SERVER_SORT_COLUMNS).find((k) => SERVER_SORT_COLUMNS[k] === serverSort.column) || ""
    : "";
  const sortColumn = serverSort ? serverColumnId : localSortColumn;
  const sortDirection = serverSort ? serverSort.direction : localSortDirection;

  function handleSort(column: string) {
    if (serverSort && onServerSortChange) {
      const apiColumn = SERVER_SORT_COLUMNS[column];
      if (!apiColumn) return;
      onServerSortChange({
        column: apiColumn,
        direction: apiColumn === serverSort.column && serverSort.direction === "asc" ? "desc" : "asc",
      });
      return;
    }
    if (column === sortColumn) {
      setSortDirection((d) => (d === "asc" ? "desc" : "asc"));
    } else {
      setSortColumn(column);
      setSortDirection("asc");
    }
  }

  const sorted = serverSort ? members : [...members].sort((a, b) => {
    let valA: string | number = "";
    let valB: string | number = "";

    switch (sortColumn) {
      case "name":
        valA = a.name;
        valB = b.name;
        break;
      case "plan":
        valA = a.plan;
        valB = b.plan;
        break;
      case "status":
        valA = a.status;
        valB = b.status;
        break;
      case "joined":
        valA = a.joined;
        valB = b.joined;
        break;
      case "expiry":
        valA = a.expiry || "";
        valB = b.expiry || "";
        break;
      case "payment":
        valA = a.lastPayment ?? 0;
        valB = b.lastPayment ?? 0;
        break;
    }

    const cmp = valA < valB ? -1 : valA > valB ? 1 : 0;
    return sortDirection === "asc" ? cmp : -cmp;
  });

  if (members.length === 0) {
    return (
      <div className="rounded-2xl border border-[var(--border)] bg-[var(--surface)] p-6">
        <EmptyState
          mascotPose="members"
          speechBubble="Ready to add your members?"
          title={t("members.no_members_yet")}
          description={t("members.start_building_your_member_list_your")}
          action={{
            label: "+ Add your first member",
            onClick: onAddMember,
          }}
          secondaryAction={
            onImportCsv
              ? {
                  label: "Import existing members (CSV)",
                  onClick: onImportCsv,
                }
              : undefined
          }
          guideTitle="How to add members"
          guideSteps={[
            "Click Add member or Import CSV",
            "Enter member contact & basic details",
            "Select their membership plan (Monthly, Annual, etc.)",
            "Save and generate instant mobile QR access",
          ]}
          guideLinkText="View 30-second guide →"
        />
      </div>
    );
  }

  return (
    <div className="rounded-[12px] border border-[var(--border)] bg-[var(--surface)] overflow-hidden shadow-[var(--shadow-sm)]">
      <div className="overflow-x-auto">
        <table className="w-full min-w-[768px]">
          {/* Head */}
          <thead className="border-b border-[var(--border)] bg-[var(--background)]">
            <tr>
              <ColHeader
                label={t("pay.member")}
                column="name"
                activeColumn={sortColumn}
                direction={sortDirection}
                onSort={handleSort}
                className="w-64"
              />
              <ColHeader
                label={t("members.plan")}
                column="plan"
                activeColumn={sortColumn}
                direction={sortDirection}
                onSort={handleSort}
              />
              <ColHeader
                label={t("common.status")}
                column="status"
                activeColumn={sortColumn}
                direction={sortDirection}
                onSort={handleSort}
              />
              <th className="px-4 py-3 text-left">
                <span className="text-xs font-medium text-[var(--text-muted)] uppercase tracking-wider">
                  {t("members.repsi_access")}
                </span>
              </th>
              <th className="px-4 py-3 text-left">
                <span className="text-xs font-medium text-[var(--text-muted)] uppercase tracking-wider">
                  {t("members.phone")}
                </span>
              </th>
              <ColHeader
                label={t("members.joined")}
                column="joined"
                activeColumn={sortColumn}
                direction={sortDirection}
                onSort={handleSort}
              />
              <ColHeader
                label={t("members.expires")}
                column="expiry"
                activeColumn={sortColumn}
                direction={sortDirection}
                onSort={handleSort}
              />
              <ColHeader
                label={t("members.last_payment")}
                column="payment"
                activeColumn={sortColumn}
                direction={sortDirection}
                onSort={handleSort}
              />
              <th className="px-4 py-3 w-12" />
            </tr>
          </thead>

          {/* Body */}
          <tbody className="divide-y divide-[var(--border)]">
            {sorted.map((member) => (
              <tr
                key={member.id}
                className="group/row hover:bg-[var(--background)] transition-colors"
              >
                {/* Member */}
                <td className="px-4 py-3">
                  <div className="flex items-center gap-3">
                    <Avatar className="h-12 w-12 flex-shrink-0">
                      {member.avatar && <AvatarImage src={member.avatar} alt={member.name} />}
                      <AvatarFallback className="text-sm">
                        {getInitials(member.name)}
                      </AvatarFallback>
                    </Avatar>
                    <div className="min-w-0">
                      <Link
                        href={`/${workspace}/members/${member.id}`}
                        className="text-sm font-medium text-[var(--text)] hover:text-[var(--primary-dark)] dark:hover:text-[var(--primary-hover)] transition-colors truncate block"
                      >
                        {member.name}
                      </Link>
                      <span className="text-xs text-[var(--text-muted)] truncate block">
                        {member.email}
                      </span>
                    </div>
                  </div>
                </td>

                {/* Plan */}
                <td className="px-4 py-3">
                  <span className="text-sm text-[var(--text-secondary)]">{member.plan}</span>
                  {member.category && member.category !== "general" && (
                    <span className="mt-0.5 block text-[11px] text-[var(--text-muted)]">
                      {sectionLabel(member.category, sections)}
                      {member.feeExempt ? " · no fee" : ""}
                      {member.rollNumber ? ` · ${member.rollNumber}` : ""}
                    </span>
                  )}
                </td>

                {/* Status */}
                <td className="px-4 py-3">
                  <span className="flex flex-col items-start gap-1.5">
                    <Badge variant={statusBadgeVariant[member.status]}>
                      {statusLabel[member.status]}
                    </Badge>
                    <PaymentBadge payment={member.payment} />
                  </span>
                </td>

                {/* Repsi Access */}
                <td className="px-4 py-3">
                  {member.repsiAccess === "Connected" || member.userId ? (
                    <span className="inline-flex items-center gap-1.5 text-xs font-medium px-2.5 py-0.5 rounded-full bg-blue-500/10 text-blue-600 dark:text-blue-400 border border-blue-500/20">
                      {richText(t("members.spanconnected"), { span: <span className="w-1.5 h-1.5 rounded-full bg-blue-500 animate-pulse" /> })}</span>
                  ) : (
                    <span className="inline-flex items-center gap-1.5 text-xs text-zinc-500 dark:text-zinc-400 bg-zinc-100 dark:bg-zinc-800/80 px-2.5 py-0.5 rounded-full border border-zinc-200 dark:border-zinc-700/60">
                      {richText(t("members.spannot_connected"), { span: <span className="w-1.5 h-1.5 rounded-full bg-zinc-400" /> })}</span>
                  )}
                </td>

                {/* Phone */}
                <td className="px-4 py-3">
                  <span className="text-sm text-[var(--text-secondary)] tabular-nums">
                    {member.phone}
                  </span>
                </td>

                {/* Joined */}
                <td className="px-4 py-3">
                  <span className="text-sm text-[var(--text-secondary)]">
                    {formatDate(member.joined)}
                  </span>
                </td>

                {/* Expires */}
                <td className="px-4 py-3">
                  <span
                    className={cn(
                      "text-sm",
                      member.status === "expiring"
                        ? "text-[var(--warning-foreground)] font-medium"
                        : member.status === "expired"
                        ? "text-[var(--error)] font-medium"
                        : "text-[var(--text-secondary)]"
                    )}
                  >
                    {member.expiry ? formatDate(member.expiry) : "—"}
                  </span>
                </td>

                {/* Last Payment */}
                <td className="px-4 py-3">
                  <span className="text-sm text-[var(--text-secondary)] tabular-nums">
                    {member.lastPayment != null ? formatCurrency(member.lastPayment) : "—"}
                  </span>
                </td>

                {/* Actions */}
                <td className="px-4 py-3">
                  <RowActions member={member} onDelete={onDeleteMember} />
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {/* Footer */}
      <div className="px-4 py-3 border-t border-[var(--border)] bg-[var(--background)]">
        {footer ?? (
          <p className="text-xs text-[var(--text-muted)]">
            {t("members.showing_members", undefined, { count: sorted.length })}</p>
        )}
      </div>
    </div>
  );
}
