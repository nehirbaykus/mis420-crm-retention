# MIS 420 - Motor Insurance Policy Lapse (Retention)
# 01: Veri temizligi. Girdi: ham CSV. Cikti: clean.csv
# Ek paket gerekmez. Calistirma dizini repo kokudur (yollar koke goredir).

dosya <- "data/raw/Motor vehicle insurance data.csv"   # ham veri
veri_sonu <- as.Date("2018-12-31")            # veri araliginin son gunu

# 1) Okuma ---------------------------------------------------------------
ilk_satir <- readLines(dosya, n = 1, warn = FALSE)
ayrac <- if (grepl(";", ilk_satir)) ";" else ","
df <- read.csv(dosya, sep = ayrac, na.strings = c("", "NA"),
               stringsAsFactors = FALSE, fileEncoding = "UTF-8-BOM")

cat("Satir:", nrow(df), "(beklenen 105555) | Sutun:", ncol(df), "(beklenen 30)\n")

gerekli <- c("ID", "Date_last_renewal", "Date_next_renewal", "Date_birth",
             "Date_driving_licence", "Date_lapse", "Lapse", "Seniority",
             "Policies_in_force", "Distribution_channel", "Payment", "Premium",
             "N_claims_year", "N_claims_history", "R_Claims_history",
             "Type_risk", "Area", "Second_driver", "Year_matriculation",
             "Power", "Type_fuel")
eksik <- setdiff(gerekli, names(df))
if (length(eksik) > 0) stop("Eksik sutun: ", paste(eksik, collapse = ", "))

# 2) Tipler --------------------------------------------------------------
for (s in grep("^Date_", names(df), value = TRUE)) {
  dolu <- sum(!is.na(df[[s]]))
  df[[s]] <- as.Date(df[[s]], format = "%d/%m/%Y")
  if (sum(!is.na(df[[s]])) < dolu) warning(s, ": okunamayan tarih var")
}
sayisal <- setdiff(gerekli, c(grep("^Date_", gerekli, value = TRUE), "Type_fuel"))
for (s in sayisal) {
  if (is.character(df[[s]])) df[[s]] <- as.numeric(sub(",", ".", df[[s]], fixed = TRUE))
}

# 3) Kalite kontrolu -----------------------------------------------------
cat("\nTekrarlanan satir:", sum(duplicated(df)), "\n")
df <- df[!duplicated(df), ]

eksik_sayi <- colSums(is.na(df))
cat("\nEksik degerler (Date_lapse'in bos olmasi normaldir):\n")
print(eksik_sayi[eksik_sayi > 0])

cat("\nPremium <= 0 olan satir:", sum(df$Premium <= 0, na.rm = TRUE), "\n")
print(summary(df$Premium))

# 4) Churn ve orneklem ---------------------------------------------------
df$churn <- ifelse(df$Lapse > 0, 1, 0)

orneklem <- df[!is.na(df$Date_next_renewal) & df$Date_next_renewal <= veri_sonu, ]
cat("\nOrneklem:", nrow(orneklem), "(proposal: 66858)\n")
cat("Churn orani (Lapse > 0): %", round(100 * mean(orneklem$churn), 1),
    " (proposal'daki yenilenmeme orani: %22.1)\n", sep = "")

# 5) Tanimi saglama: Lapse > 0 ile yenilenmeme ayni mi? -----------------
# Yenilendi = ayni ID'nin, bu yenileme tarihinde veya sonrasinda baslayan
# bir satiri daha var.
son_yenileme <- tapply(as.numeric(df$Date_last_renewal), df$ID, max, na.rm = TRUE)
son <- son_yenileme[as.character(orneklem$ID)]
orneklem$churn_yenileme <- ifelse(son >= as.numeric(orneklem$Date_next_renewal), 0, 1)

cat("\nIki tanimin karsilastirmasi:\n")
print(table(Lapse_churn = orneklem$churn, Yenilenmeme = orneklem$churn_yenileme))
cat("Ayni sonucu verme orani: %",
    round(100 * mean(orneklem$churn == orneklem$churn_yenileme), 1), "\n", sep = "")
cat("Yenilenmeme orani: %", round(100 * mean(orneklem$churn_yenileme), 1), "\n", sep = "")

# 6) Sizinti kontrolu: hasar gecmisi gelecegi iceriyor mu? ---------------
# Hasar gecmisi ID icinde yillar boyunca hic degismiyorsa, eski satirlara
# sonraki yillarin hasarlari da yazilmis demektir.
cok <- df[df$ID %in% df$ID[duplicated(df$ID)], ]
hasarli <- tapply(cok$N_claims_year, cok$ID, sum, na.rm = TRUE) > 0
farkli <- tapply(cok$N_claims_history, cok$ID, function(x) length(unique(x))) > 1
cat("\nBirden cok yili ve hasari olan ID'lerde hasar gecmisi yildan yila degisenler: %",
    round(100 * mean(farkli[hasarli]), 1), "\n", sep = "")

# 7) Yeni degiskenler ve etiketler ---------------------------------------
yil_farki <- function(son, ilk) floor(as.numeric(son - ilk) / 365.25)
orneklem$driver_age    <- yil_farki(orneklem$Date_next_renewal, orneklem$Date_birth)
orneklem$licence_years <- yil_farki(orneklem$Date_next_renewal, orneklem$Date_driving_licence)
orneklem$renewal_year  <- as.integer(format(orneklem$Date_next_renewal, "%Y"))
orneklem$vehicle_age   <- orneklem$renewal_year - orneklem$Year_matriculation

orneklem$channel       <- factor(orneklem$Distribution_channel, c(0, 1), c("Agent", "Broker"))
orneklem$payment       <- factor(orneklem$Payment, c(0, 1), c("Annual", "Half-yearly"))
orneklem$area          <- factor(orneklem$Area, c(0, 1), c("Rural", "Urban"))
orneklem$vehicle_type  <- factor(orneklem$Type_risk, 1:4,
                                 c("Motorbike", "Van", "Passenger car", "Agricultural"))
orneklem$second_driver <- factor(orneklem$Second_driver, c(0, 1), c("No", "Yes"))
orneklem$fuel          <- ifelse(is.na(orneklem$Type_fuel), "Unknown", orneklem$Type_fuel)

cat("\nYas ve ehliyet kontrolu:\n")
print(summary(orneklem[, c("driver_age", "licence_years", "vehicle_age")]))
cat("18 yasindan kucuk veya 100 yasindan buyuk:",
    sum(orneklem$driver_age < 18 | orneklem$driver_age > 100, na.rm = TRUE), "\n")

# 8) Kaydetme ------------------------------------------------------------
# Lapse ve Date_lapse sonucu verdigi, Value_vehicle ise 31/12/2019 degeri
# oldugu icin (veri doneminden sonra) bilerek alinmadi.
# churn_yenileme yalnizca saglama icindir, modele GIRMEZ.
clean <- orneklem[, c("ID", "Date_next_renewal", "renewal_year", "churn", "churn_yenileme",
                      "Seniority", "Policies_in_force", "channel", "payment", "Premium",
                      "N_claims_history", "R_Claims_history",
                      "vehicle_type", "area", "driver_age", "licence_years",
                      "second_driver", "vehicle_age", "Power", "fuel")]
write.csv(clean, "data/processed/clean.csv", row.names = FALSE)
cat("\nclean.csv yazildi:", nrow(clean), "satir,", ncol(clean), "sutun\n")

# 9) Ilk bakis: segmentlere gore churn (%) --------------------------------
for (s in c("channel", "area", "vehicle_type", "payment", "renewal_year")) {
  cat("\n", s, "\n", sep = "")
  print(round(100 * tapply(clean$churn, clean[[s]], mean), 1))
}
