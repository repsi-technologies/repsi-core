import { redirect } from "next/navigation";

/** Adding a member happens in the dialog on the members page, which offers the gym's own plans. */
export default async function NewMemberPage({ params }: { params: Promise<{ workspace: string }> }) {
  redirect(`/${(await params).workspace}/members?add=1`);
}
