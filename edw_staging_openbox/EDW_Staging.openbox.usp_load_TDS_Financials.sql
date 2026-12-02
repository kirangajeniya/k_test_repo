-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_TDS_Financials


CREATE PROCEDURE [openbox].[usp_load_TDS_Financials]
AS

/*************************************************************************************************
**
** 2023/Q4 Openbox DevTeam - Brent Dej, Robert McGonigle, Vladimir Savchuk, Vsevolod Posviatenko
**
**	2025-06-02	Vsevolod Posviatenko	DENG-43 Additional premium transaction type added
**
*************************************************************************************************/

SET NOCOUNT ON
SET ANSI_WARNINGS OFF
SET XACT_ABORT ON

-- variable declarations for ETL Controller logging
DECLARE @vs_process_name VARCHAR(100) ,
@vn_last_processed_event_id BIGINT ,
@vn_max_event_id BIGINT ,
@vdt_process_start_datetime DATETIME ,
@vdt_process_end_datetime DATETIME ,
@vn_rows_processed BIGINT ,
@vdt_data_datetime DATETIME ,
@vs_user_message VARCHAR(8000) ,
@vn_error INT ,
@vn_error_severity INT ,
@vn_error_state INT ,
@vs_object_name VARCHAR(50)

SET @vn_error                   = 0
SET @vs_process_name            = OBJECT_SCHEMA_NAME(@@PROCID)+'.'+OBJECT_NAME(@@PROCID)
SET @vn_rows_processed          = 0
SET @vdt_process_start_datetime = CURRENT_TIMESTAMP

BEGIN TRY
BEGIN TRANSACTION

-- main processing logic

TRUNCATE TABLE [openbox].[TDS_Financials]


DECLARE @current_partition_start_date DATETIME
SET @current_partition_start_date = (SELECT TOP 1 current_partition_date FROM EDW_PREPROD.dbo.partition_manager)

INSERT INTO [openbox].[TDS_Financials]
SELECT
	NULL AS PolicyCoverageCode,
	NULL AS RIPolicyCoverageCode,
	'LSD' + CONVERT(VARCHAR(17),ISNULL(ps.external_original_section_key, ps.external_key)) AS PolicySectionDetailCode,
	NULL AS RIPolicySectionDetailCode,
	CONVERT(VARCHAR,ETL.dbo.get_sql_date(t.transaction_day_key),101) AS Time_TransactionDate,
	apm.DAY_CODE AS Time_AccountingDate,
	apm.DAY_CODE AS Time_ReportingDate,
	mt_entry.DAY_CODE AS Time_EntryDate,
	mt_afrom.DAY_CODE AS Time_AccountedFromDate,
	mt_ato.DAY_CODE AS Time_AccountedToDate,
	REPLACE(ap.accounting_period_code, '/', 'M') AS Time_AccountingPeriod,
	CONVERT(VARCHAR,ETL.dbo.get_sql_date(t.transaction_day_key),101) AS Time_GeniusTransactionDate,
	-9999 AS Participant_MajorParticipantCode,
	NULL AS Participant_MinorParticipantCode,
	'3' AS JournalTypeCode,
	CASE
		WHEN tp.sTypeOfPremiumBasis = 'ADDITIONAL PREMIUM' THEN 'LR2'
		WHEN tp.sTypeOfPremiumBasis = 'RETURNED PREMIUM' THEN 'LR3'
		ELSE 'PRM'
	END AS TransactionTypeCode,
	CASE WHEN tt.external_group = 'Premiums' THEN 'PRM' ELSE 'LR' + CONVERT(VARCHAR, tt.external_key) END AS RevenueCode,
	currency.OrigCurrencyCode AS OrigCurrencyCode,
	'1' AS GrossRICode,
	CASE WHEN tt.external_group = 'Premiums' THEN 'Y' ELSE '-9999' END AS PremiumFlag,
	CASE WHEN tt.external_group = 'Premiums' THEN '1' ELSE '2' END AS AccumulationSequence,
	CASE WHEN ss.section_status_name = 'VOID'
            OR ss.section_status_name LIKE 'Submission%'
            OR ss.section_status_name LIKE 'Quote%'
            OR ss.section_status_name = 'Declined'
        THEN 0.00
        ELSE ISNULL(t.transaction_amount,
            t.estimated_transaction_amount)
				END AS TransactionAmount,
	CASE WHEN ss.section_status_name = 'VOID'
            OR ss.section_status_name LIKE 'Submission%'
            OR ss.section_status_name LIKE 'Quote%'
            OR ss.section_status_name = 'Declined'
        THEN 0.00
        ELSE 
		CAST(ISNULL(t.transaction_amount/t.exchange_rate,t.estimated_transaction_amount/t.exchange_rate) AS MONEY)
	END AS TransactionAmountUSD,
	t.exchange_rate AS ExchangeRate,
	'LL' + CONVERT(VARCHAR,t.raw_underwriting_transaction_key + 1000000) AS AuditNumber,
	0.00 AS CededPremiumPercentage,
	t.external_key AS StatsLedgerSeq,
	CONVERT(VARCHAR,t.earnings_start_date,101) AS EarningsStart,
	CONVERT(VARCHAR,t.earnings_end_date,101) AS EarningsEnd,
	CONVERT(VARCHAR(100),DATEDIFF("d", t.earnings_start_date, t.earnings_end_date)) AS TotalEarningDays,
	0.00 AS Participant_ShareOfWhole,
	t.raw_underwriting_transaction_key + 1000000 AS StatsHeaderSeq,
	COALESCE(edw_p.CompanyCode, '-9999') AS PayeeCode,
	'-9999' AS ClaimsSectionCode,
	0 AS StatsSecSeq,
	0 AS StatsAmtSeq,
	0 AS StatsPostingSeq,
	COALESCE(origbkr.CompanyCode, '-9999') AS OrigBrkrCode,
	COALESCE(tb.be_cd, '-9999') AS TransactionBranchCode,
	COALESCE(tb2.CompanyCode, '-9999') AS TransactionBrokerCode,
	'AWAL' AS TransactionInsurerCode,
	COALESCE(tass.CompanyCode, '-9999') AS TransactionAssuredCode,
	'-9999' AS NarrativeGroupCode,
	'Premium' AS TransDesc,
	ps.policy_section_reference AS TransactionRef1,
	'' AS TransactionRef2,
	0.00 AS ClosedAmtOrig,
	0.00 AS ClosedAmtAcct,
	0.00 AS TotAllocAmtOrig,
	0.00 AS TotAllocAmtUSD,
	0.00 AS SettXDiffUSD,
	0.00 AS WriteOffOrig,
	0.00 AS WriteOffUSD,
	0.00 AS WriteOffSett,
	NULL AS WriteOffSettCurr,
	'1900-01-01' AS SettlementDueDate,
	'2' AS AllocationStatus,
	0.00 AS TotUnallocAmtOrig,
	0.00 AS TotUnallocAmtUSD,
	'-9999' AS PreAllocationGroup,
	COALESCE(elob.LineOfBusinessCode, '-9999') AS LineOfBusinessCode,
	COALESCE(elob.LineOfBusinessName, 'Uncoded') AS LineOfBusiness,
	'-9999' AS TransactionASLOB,
	0.00 AS ICP,
	'Gross' AS ICPFlag,
	REPLACE(ap.accounting_period_code, '/', 'M') AS Time_AdjustedAccountingPeriod,
	NULL AS FairFax_Worldwide,
	COALESCE(dep.department_code, '-9999') AS TXN_PROD_DEPT_CD,
	ISNULL(psd.actual_signed_line_percentage, psd.estimated_signed_line_percentage) AS SIGN_LN_PCT,
	psd.actual_signed_line_percentage AS ACTL_SGN_LN_PCT,
	psd.signed_order_percentage AS ACTL_SGN_ORDER_PCT,
	t.risk_code_split_percentage AS RSK_CD_SPLT_PCT,
	1 AS source_key,
	NULL AS EDW_AUDIT_NUMBER,
	NULL AS CONCATENATED_AUDIT_STRING,
	NULL AS HASH_BYTE_AUDIT_NUMBER,
	'L' + CONVERT(VARCHAR(17),p.external_key) AS PolicyCode,
	RD2.RD2Code AS REINSDESIGNATIONCODE2,
	tt.transaction_type_group AS TransactionTypeGroup
FROM 
	Insight.mapping.openbox_underwriting_transactions t
    LEFT JOIN Insight.dbo.accounting_periods ap ON t.accounting_period_key = ap.accounting_period_key
    LEFT JOIN EDW_PREPROD.dbo.MAP_TIME apm ON RIGHT(CONVERT(VARCHAR, ap.accounting_period_start_date, 101),
                                    4) + 'M'
                                    + LEFT(CONVERT(VARCHAR, ap.accounting_period_start_date, 101),
                                    2) + 'D'
                                    + SUBSTRING(CONVERT(VARCHAR, ap.accounting_period_start_date, 101),
                                    4, 2) = apm.DAY_CODE
    LEFT JOIN Insight.mapping.transaction_types tt ON t.transaction_type_mapping_key = tt.transaction_type_mapping_key
    LEFT JOIN Insight.mapping.policies p ON t.policy_mapping_key = p.policy_mapping_key
	LEFT JOIN Insight.mapping.branches br ON p.branch_mapping_key = br.branch_mapping_key
    LEFT JOIN Insight.mapping.brokers b ON p.broker_mapping_key = b.broker_mapping_key
    LEFT JOIN EDW_Staging.openbox.Company edw_p ON edw_p.CompanyCode = 'LR' + CAST(b.external_key AS VARCHAR(100)) AND edw_p.PayeeFlag = 'Y'
    LEFT JOIN Insight.mapping.policy_section_details psd ON t.policy_section_detail_mapping_key = psd.policy_section_detail_mapping_key
    INNER JOIN Insight.mapping.policy_sections ps ON t.policy_section_mapping_key = ps.policy_section_mapping_key
    LEFT JOIN Insight.mapping.assureds a ON p.assured_mapping_key = a.assured_mapping_key
    LEFT JOIN Insight.mapping.section_statuses ss ON ps.section_status_mapping_key = ss.section_status_mapping_key
    LEFT JOIN Insight.mapping.line_of_business lob ON psd.line_of_business_mapping_key = lob.line_of_business_mapping_key
    LEFT JOIN EDW_PREPROD.dbo.MAP_TIME mt_afrom ON mt_afrom.DAY_CODE = RIGHT(CONVERT(VARCHAR, t.earnings_start_date, 101),
                                    4) + 'M'
                                    + LEFT(CONVERT(VARCHAR, t.earnings_start_date, 101),
                                    2) + 'D'
                                    + SUBSTRING(CONVERT(VARCHAR, t.earnings_start_date, 101),
                                    4, 2)
    LEFT JOIN EDW_PREPROD.dbo.MAP_TIME mt_ato ON RIGHT(CONVERT(VARCHAR, t.earnings_end_date, 101),
                                    4) + 'M'
                                    + LEFT(CONVERT(VARCHAR, t.earnings_end_date, 101),
                                    2) + 'D'
                                    + SUBSTRING(CONVERT(VARCHAR, t.earnings_end_date, 101),
                                    4, 2) = mt_ato.DAY_CODE
    LEFT JOIN EDW_PREPROD.dbo.MAP_TIME mt_entry ON RIGHT(CONVERT(VARCHAR, t.insert_datetime, 101),
                                    4) + 'M'
                                    + LEFT(CONVERT(VARCHAR, t.insert_datetime, 101),
                                    2) + 'D'
                                    + SUBSTRING(CONVERT(VARCHAR, t.insert_datetime, 101),
                                    4, 2) = mt_entry.DAY_CODE
    LEFT JOIN Insight.mapping.currencies cur ON t.currency_mapping_key = cur.currency_mapping_key
    LEFT JOIN EDW_Staging.openbox.OriginalCurrency currency ON cur.currency_code = currency.OrigCurrencyCode COLLATE DATABASE_DEFAULT
    LEFT JOIN EDW_PREPROD.dbo.MAP_TIME mt_txn ON RIGHT(CONVERT(VARCHAR, ETL.dbo.get_sql_date(t.transaction_day_key), 101),
                                    4) + 'M'
                                    + LEFT(CONVERT(VARCHAR, ETL.dbo.get_sql_date(t.transaction_day_key), 101),
                                    2) + 'D'
                                    + SUBSTRING(CONVERT(VARCHAR, ETL.dbo.get_sql_date(t.transaction_day_key), 101),
                                    4, 2) = mt_txn.DAY_CODE
    LEFT JOIN EDW_Staging.openbox.Company origbkr ON 'LR' + CAST(b.external_key AS VARCHAR(100)) = origbkr.CompanyCode AND origbkr.OriginalBrokerFlag = 'Y'
	LEFT JOIN AW_STG.kalido.att_TXN_BRCH tb ON tb.be_cd = br.branch_code COLLATE DATABASE_DEFAULT
    LEFT JOIN EDW_Staging.openbox.Company tb2 ON 'LR' + CAST(b.external_key AS VARCHAR(100)) = tb2.CompanyCode AND tb2.TransactionBrokerFlag = 'Y' 
    LEFT JOIN EDW_Staging.openbox.Company tass ON 'LR' + CAST(a.external_key AS VARCHAR(100)) = tass.CompanyCode AND tass.TransactionAssuredFlag = 'Y' 
    LEFT JOIN Insight.mapping.departments dep ON psd.department_mapping_key = dep.department_mapping_key
    LEFT JOIN EDW_Staging.openbox.TransactionLineOfBusiness elob ON lob.line_of_business_code = elob.LineOfBusinessCode COLLATE DATABASE_DEFAULT
    LEFT JOIN EDW_Staging.openbox.RD2Code RD2 ON RD2.PolicyCode = 'L' + CONVERT(VARCHAR(17),p.external_key) AND RD2.SectionCode = 'LS' + CONVERT(VARCHAR(17),ps.external_original_section_key)
	LEFT JOIN SRC_LLOYDS_DB.dbo.PolicyLiability PL ON PL.lPolicyLiabilityKey = t.external_key
	LEFT join SRC_LLOYDS_DB.dbo.TypeOfPremiumBasis tp on PL.lTypeOfPremiumBasisKey = tp.lTypeOfPremiumBasisKey
WHERE 
	p.business_type_key = 2 AND
	t.section_status_mapping_key NOT IN (15, 2, 5, 11) AND
	ps.section_status_mapping_key NOT IN (15, 2, 5, 11) AND
	ETL.dbo.get_sql_date(t.transaction_day_key) >= (@current_partition_start_date - 31)

UPDATE EDW_Staging.openbox.TDS_Financials
	SET HASH_BYTE_AUDIT_NUMBER = CAST(HASHBYTES('MD5',CONCAT(
			PolicySectionDetailCode,
			LTRIM(RTRIM(TransactionRef1)),
			RevenueCode,
			AuditNumber,
			StatsLedgerSeq,
			CAST(Time_TransactionDate AS DATE),
			TransactionAmount)) AS VARCHAR(20)),
		CONCATENATED_AUDIT_STRING = CAST(CONCAT(PolicySectionDetailCode,'_',
			LTRIM(RTRIM(TransactionRef1)),'_',
			RevenueCode,'_',
			AuditNumber,'_',
			StatsLedgerSeq,'_',
			CAST(Time_TransactionDate AS DATE),
			TransactionAmount) AS VARCHAR(200))

-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[TDS_Financials];
SET @vn_last_processed_event_id = SCOPE_IDENTITY()
SET @vdt_process_end_datetime   = CURRENT_TIMESTAMP
SET @vn_max_event_id            = ISNULL(@vn_last_processed_event_id, @vn_max_event_id)
SELECT  @vdt_data_datetime = (SELECT sql_date FROM ETL.dbo.day WHERE today = 1);

-- Update etl_controller, flag SUCCESS
EXEC etl.dbo.update_etl_controller @ps_process_name            = @vs_process_name,
@pn_rows_processed          = @vn_rows_processed,
@pdt_data_datetime          = @vdt_data_datetime,
@pdt_process_start_datetime = @vdt_process_start_datetime,
@pdt_process_end_datetime   = @vdt_process_end_datetime,
@pn_error_number            = @vn_error,
@ps_comment                 = NULL,
@pn_max_processed_event_id  = @vn_max_event_id

COMMIT TRANSACTION;
END TRY

BEGIN CATCH

IF @@TRANCOUNT > 0
BEGIN
ROLLBACK TRANSACTION;
END

-- Gather info for etl_controller logging
SET @vn_error                 = ERROR_NUMBER()
SET @vdt_process_end_datetime = CURRENT_TIMESTAMP
SET @vs_user_message          = ERROR_MESSAGE()

-- Update etl_controller, flag FAILURE
EXEC etl.dbo.update_etl_controller @ps_process_name            = @vs_process_name,
@pn_rows_processed          = @vn_rows_processed,
@pdt_process_start_datetime = @vdt_process_start_datetime,
@pdt_data_datetime          = @vdt_data_datetime,
@pdt_process_end_datetime   = @vdt_process_end_datetime,
@pn_error_number            = @vn_error,
@ps_comment                 = @vs_user_message,
@pn_max_processed_event_id  = @vn_max_event_id

-- Log FAILURE in error_log table
EXEC etl.dbo.insert_error_log @process_name = @vs_process_name,
@object_name  = @vs_object_name,
@user_message = @vs_user_message,
@status       = 0,
@remedy       = 'Contact EDW2 team'

-- Raise error to SQL Agent
SET @vn_error_severity = ERROR_SEVERITY()
SET @vn_error_state = ERROR_STATE()
RAISERROR ( @vs_user_message, @vn_error_severity, @vn_error_state )

END CATCH
