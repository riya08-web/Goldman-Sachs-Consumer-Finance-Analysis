import pandas as pd
import matplotlib.pyplot as plt

# Load the cleaned loan dataset
df = pd.read_csv("loans_clean.csv")

# Check the dataset
print("Total loan records:", len(df))
print("Available columns:", df.columns.tolist())

# Load customer data
customers = pd.read_csv("customer.csv")

# Select customer ID and annual income
customers = customers[["customer_id", "annual_inc"]]

# Merge loan and customer data
df = df.merge(customers, on="customer_id", how="left")

# Check the merged data
print("Merged records:", len(df))
print("Missing annual income:", df["annual_inc"].isnull().sum())
print("Customer income data added successfully!")

# Calculate Payment-to-Income (PTI) percentage
df["PTI"] = (
    (df["installment"] * 12) / df["annual_inc"]
) * 100

# Check PTI values
print("PTI calculation completed.")
print(df[["installment", "annual_inc", "PTI"]].head())

# Identify high-risk loans

high_risk = df[
    (df["loan_status"] == "Late (31–120)") |
    (
        df["grade"].isin(["E", "F", "G"]) &
        (df["PTI"] > 15)
    )
].copy()

# Check high-risk loans
print("Total high-risk loans:", len(high_risk))
print(high_risk[["loan_status", "grade", "PTI", "funded_amount"]].head())

print("Loan status categories:")
print(df["loan_status"].value_counts())

# Create high-risk watchlist

high_risk = high_risk.sort_values(
    by="funded_amount",
    ascending=False
)

high_risk.to_csv("high_risk_watchlist.csv", index=False)

print("High-risk watchlist saved successfully!")

# Create risk summary

summary = high_risk.groupby(
    ["state", "grade", "loan_status"]
).agg(
    total_loans=("loan_id", "count"),
    amount_at_risk=("funded_amount", "sum")
).reset_index()

with open("risk_summary.txt", "w") as file:
    file.write("HIGH-RISK LOAN SUMMARY\n\n")
    file.write(summary.to_string(index=False))

print("Risk summary saved successfully!")

# Create chart of amount at risk by state

state_risk = high_risk.groupby("state")["funded_amount"].sum().sort_values(ascending=False).head(10)

plt.figure(figsize=(10, 6))
state_risk.plot(kind="bar")

plt.title("Top 10 States by High-Risk Loan Amount")
plt.xlabel("State")
plt.ylabel("Amount at Risk")

plt.tight_layout()
plt.savefig("risk_by_state.png")
plt.close()

print("Risk chart saved successfully!")
