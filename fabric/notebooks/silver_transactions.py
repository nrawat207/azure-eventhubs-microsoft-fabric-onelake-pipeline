# Silver layer for transactions in the Fabric Lakehouse (PySpark).
#
# Reads the bronze Delta table written by the Eventstream, keeps the latest row per transactionId,
# and MERGEs it into silver_transactions. Delivery is at-least-once, so this step is what removes
# duplicates in the analytics path.
#
# Idempotent: re-running with the same bronze data leaves silver_transactions unchanged.
# A row is only updated when the incoming eventTimeUtc is not older than the stored one.
#
# Assumption: bronze_transactions has the contract columns (contracts/transaction.v1.schema.json).
# Attach this notebook to the Lakehouse that holds bronze_transactions before running it.

from pyspark.sql import Window
from pyspark.sql import functions as F
from delta.tables import DeltaTable

BRONZE_TABLE = "bronze_transactions"
SILVER_TABLE = "silver_transactions"

CONTRACT_COLUMNS = [
    "schemaVersion",
    "transactionId",
    "eventTimeUtc",
    "accountToken",
    "merchantId",
    "amountMinor",
    "currency",
    "channel",
    "status",
    "countryCode",
]

bronze = (
    spark.table(BRONZE_TABLE)
    .select(*CONTRACT_COLUMNS)
    .withColumn("eventTimeUtc", F.to_timestamp("eventTimeUtc"))
    .withColumn("amountMinor", F.col("amountMinor").cast("long"))
)

# Keep one row per transactionId: the latest event time wins.
latest_per_txn = Window.partitionBy("transactionId").orderBy(F.col("eventTimeUtc").desc())
deduped = (
    bronze.withColumn("_rn", F.row_number().over(latest_per_txn))
    .filter(F.col("_rn") == 1)
    .drop("_rn")
)

if not spark.catalog.tableExists(SILVER_TABLE):
    deduped.limit(0).write.format("delta").saveAsTable(SILVER_TABLE)

(
    DeltaTable.forName(spark, SILVER_TABLE)
    .alias("t")
    .merge(deduped.alias("s"), "t.transactionId = s.transactionId")
    .whenMatchedUpdateAll(condition="s.eventTimeUtc >= t.eventTimeUtc")
    .whenNotMatchedInsertAll()
    .execute()
)

print(f"Merged {deduped.count()} distinct transactions into {SILVER_TABLE}.")
