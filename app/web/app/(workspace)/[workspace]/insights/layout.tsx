import { ExtraNotice } from "@/components/pay/extra-notice";

export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <ExtraNotice code="ai_insights" />
      {children}
    </>
  );
}
