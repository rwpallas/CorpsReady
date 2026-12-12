/**
 * SENTINEL Nutrition Vision & Label OCR Backend Module
 * - parseNutritionLabelText: Deterministic parser for FDA / MRE / DFAC Nutrition Facts text.
 * - analyzePlatedMealPhoto: Enforces OPSEC EXIF stripping before optional Gemini Vision estimation
 *   (or deterministic sandbox estimation when GEMINI_API_KEY is unset).
 */

export interface ScannedMacroResult {
  title: string;
  calories: number;
  proteinGrams: number;
  carbsGrams: number;
  fatGrams: number;
  sodiumMg: number;
  sourceMode: string;
  confidenceLabel: string;
  exifStripped: true;
  detectedItems: string[];
}

export function parseNutritionLabelText(ocrText: string): ScannedMacroResult | null {
  const normalized = ocrText.replace(/\r?\n/g, " ");

  const extractNum = (patterns: RegExp[]): number | null => {
    for (const rx of patterns) {
      const m = normalized.match(rx);
      if (m && m[1]) {
        const val = Number(m[1]);
        if (!Number.isNaN(val)) return Math.round(val);
      }
    }
    return null;
  };

  const calories = extractNum([/calories\s*[:\-]?\s*(\d{2,4})/i]);
  const protein = extractNum([/protein\s*[:\-]?\s*(\d{1,3})\s*g?/i]);
  const carbs = extractNum([/total\s*carb(?:ohydrate)?s?\s*[:\-]?\s*(\d{1,3})\s*g?/i, /carbs?\s*[:\-]?\s*(\d{1,3})\s*g?/i]);
  const fat = extractNum([/total\s*fat\s*[:\-]?\s*(\d{1,3})\s*g?/i, /\bfat\s*[:\-]?\s*(\d{1,3})\s*g?/i]);
  const sodium = extractNum([/sodium\s*[:\-]?\s*(\d{1,4})\s*mg?/i]);

  if (calories === null && protein === null && carbs === null && fat === null) {
    return null;
  }

  const p = protein ?? 0;
  const c = carbs ?? 0;
  const f = fat ?? 0;
  const kcal = calories ?? p * 4 + c * 4 + f * 9;

  return {
    title: "Scanned Nutrition Label",
    calories: kcal,
    proteinGrams: p,
    carbsGrams: c,
    fatGrams: f,
    sodiumMg: sodium ?? 0,
    sourceMode: "Nutrition Label OCR",
    confidenceLabel: "High (Printed Label)",
    exifStripped: true,
    detectedItems: ["Extracted from printed Nutrition Facts panel"],
  };
}

export async function analyzePlatedMealPhoto(params: {
  imageBase64?: string;
  mealHint?: string;
  opsecExifStripped: boolean;
}): Promise<ScannedMacroResult> {
  if (!params.opsecExifStripped) {
    throw new Error("OPSEC_VIOLATION: Client must strip EXIF/GPS metadata prior to uploading meal photos.");
  }

  const hint = (params.mealHint ?? "").trim();
  const apiKey = process.env.GEMINI_API_KEY;

  // Live Gemini Vision path when GEMINI_API_KEY is configured in production backend .env
  if (apiKey && params.imageBase64) {
    try {
      const resp = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${encodeURIComponent(apiKey)}`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            contents: [
              {
                parts: [
                  {
                    text: `Estimate the macronutrients for this plated meal${hint ? ` (user note: ${hint})` : ""}. Return ONLY valid JSON with keys: title (string), calories (integer), proteinGrams (integer), carbsGrams (integer), fatGrams (integer), sodiumMg (integer), detectedItems (array of short strings).`,
                  },
                  {
                    inline_data: {
                      mime_type: "image/jpeg",
                      data: params.imageBase64,
                    },
                  },
                ],
              },
            ],
            generationConfig: { responseMimeType: "application/json" },
          }),
        }
      );

      if (resp.ok) {
        const data = (await resp.json()) as any;
        const rawText = data?.candidates?.[0]?.content?.parts?.[0]?.text;
        if (rawText) {
          const parsed = JSON.parse(rawText);
          return {
            title: String(parsed.title || hint || "Scanned Plated Meal"),
            calories: Math.max(0, Math.round(Number(parsed.calories) || 0)),
            proteinGrams: Math.max(0, Math.round(Number(parsed.proteinGrams) || 0)),
            carbsGrams: Math.max(0, Math.round(Number(parsed.carbsGrams) || 0)),
            fatGrams: Math.max(0, Math.round(Number(parsed.fatGrams) || 0)),
            sodiumMg: Math.max(0, Math.round(Number(parsed.sodiumMg) || 500)),
            sourceMode: "SENTINEL Vision AI (Gemini)",
            confidenceLabel: "AI Estimate (±15–20%)",
            exifStripped: true,
            detectedItems: Array.isArray(parsed.detectedItems) ? parsed.detectedItems.map(String) : ["Plated meal items"],
          };
        }
      }
    } catch {
      // Fall through cleanly to deterministic estimator if upstream fails
    }
  }

  // Deterministic sandbox fallback (used when GEMINI_API_KEY is not set)
  const lower = hint.toLowerCase();
  if (lower.includes("steak") || lower.includes("beef")) {
    return {
      title: hint || "Steak, Potato & Greens Plate",
      calories: 710,
      proteinGrams: 56,
      carbsGrams: 58,
      fatGrams: 26,
      sodiumMg: 780,
      sourceMode: "SENTINEL Vision Sandbox",
      confidenceLabel: "Editable Estimate",
      exifStripped: true,
      detectedItems: ["8 oz sirloin steak", "1 med sweet potato", "1.5 cups roasted greens"],
    };
  }
  if (lower.includes("egg") || lower.includes("breakfast") || lower.includes("oat")) {
    return {
      title: hint || "DFAC Breakfast Plate",
      calories: 640,
      proteinGrams: 38,
      carbsGrams: 58,
      fatGrams: 26,
      sodiumMg: 840,
      sourceMode: "SENTINEL Vision Sandbox",
      confidenceLabel: "Editable Estimate",
      exifStripped: true,
      detectedItems: ["3 scrambled eggs", "1 cup oatmeal", "2 turkey sausage links"],
    };
  }
  if (lower.includes("bowl") || lower.includes("burrito") || lower.includes("chipotle")) {
    return {
      title: hint || "High-Protein Burrito Bowl",
      calories: 790,
      proteinGrams: 58,
      carbsGrams: 84,
      fatGrams: 22,
      sodiumMg: 1280,
      sourceMode: "SENTINEL Vision Sandbox",
      confidenceLabel: "Editable Estimate",
      exifStripped: true,
      detectedItems: ["Double grilled chicken", "White rice + black beans", "Fajita veggies + salsa"],
    };
  }

  return {
    title: hint || "DFAC Chicken, Rice & Vegetables Plate",
    calories: 630,
    proteinGrams: 52,
    carbsGrams: 70,
    fatGrams: 13,
    sodiumMg: 740,
    sourceMode: "SENTINEL Vision Sandbox",
    confidenceLabel: "Editable Estimate",
    exifStripped: true,
    detectedItems: ["7 oz grilled chicken breast", "1.5 cups steamed rice", "1 cup broccoli"],
  };
}
