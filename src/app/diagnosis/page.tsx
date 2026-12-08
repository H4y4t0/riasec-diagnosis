import type { Metadata } from "next";
import { Quiz } from "../../components/Quiz";

export const metadata: Metadata = { title: "診断" };

export default function DiagnosisPage() {
  return <Quiz />;
}
