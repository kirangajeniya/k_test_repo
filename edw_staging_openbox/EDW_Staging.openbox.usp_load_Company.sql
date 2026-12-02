-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_Company


CREATE PROCEDURE [openbox].[usp_load_Company]
AS

/*************************************************************************************************
**
** 2023/Q4 Openbox DevTeam - Brent Dej, Robert McGonigle, Vladimir Savchuk, Vsevolod Posviatenko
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

/*
SELECT TOp 10 * FROM [EDW_Staging].dbo.STG_CBE_Broker_LLYDS
SELECT TOp 10 * FROM [EDW_Staging].dbo.STG_CBE_Company_LLYDS

SELECT TOp 10 PROD_NBR, DomicileState, RoleCode, * FROM [EDW_Staging].openbox.Company WHERE DomicileState != '-9999' AND CompanyCode = 'LR256332'
--AND RoleCode NOT IN ('ASD', 'BKR')

exec edw_preprod.cognos.usp_load_att_bill_company
exec edw_preprod.dbo.usp_load_att_bill_company

exec edw_preprod.cognos.usp_load_att_cedng_company
exec edw_preprod.dbo.usp_load_att_cedng_company

exec edw_preprod.cognos.usp_load_att_brkr_company
exec edw_preprod.dbo.usp_load_att_brkr_company

SELECT TOp 10 BILL_COMPANY_CD, BILL_PROD_NBR, BILL_PROD_KEY FROM EDW_PREPROD.dbo.att_bill_company WHERE END_DATE = '9999-12-31 00:00:00.000' AND BILL_COMPANY_CD = 'LR257251'
SELECT TOp 10 BILL_COMPANY_CD, BILL_PROD_NBR, BILL_PROD_KEY FROM EDW_PREPROD.cognos.att_bill_company WHERE END_DATE = '9999-12-31 00:00:00.000' AND BILL_COMPANY_CD = 'LR257251'


SELECT TOp 10 BRKR_COMPANY_CD, BRKR_PROD_KEY, BRKR_PROD_NBR FROM EDW_PREPROD.dbo.att_brkr_company WHERE END_DATE = '9999-12-31 00:00:00.000' AND BRKR_COMPANY_CD = 'LR576'
SELECT TOp 10 BRKR_COMPANY_CD, BRKR_PROD_KEY, BRKR_PROD_NBR FROM EDW_PREPROD.cognos.att_brkr_company WHERE END_DATE = '9999-12-31 00:00:00.000' AND BRKR_COMPANY_CD = 'LR576'


SELECT TOp 10 CEDNG_COMPANY_CD, CEDING_STATE, START_DATE, * FROM EDW_PREPROD.cognos.att_cedng_company WHERE END_DATE = '9999-12-31 00:00:00.000' AND CEDNG_COMPANY_CD = 'LR256332' ORDER BY 3 DESC
SELECT TOp 10 CEDNG_COMPANY_CD, CEDING_STATE, START_DATE, * FROM EDW_PREPROD.dbo.att_cedng_company WHERE END_DATE = '9999-12-31 00:00:00.000' AND CEDNG_COMPANY_CD = 'LR256332' ORDER BY 3 DESC


SELECT CEDING_STATE, COUNT(*) FROM EDW_PREPROD.dbo.att_cedng_company WHERE END_DATE = '9999-12-31 00:00:00.000' GROUP BY CEDING_STATE ORDER BY CEDING_STATE
SELECT CEDING_STATE, COUNT(*) FROM EDW_PREPROD.cognos.att_cedng_company WHERE END_DATE = '9999-12-31 00:00:00.000' GROUP BY CEDING_STATE ORDER BY CEDING_STATE


*/

-- main processing logic

DROP TABLE IF EXISTS #opbTemp
TRUNCATE TABLE [openbox].[Company]

SELECT [CompanyCode],[CompanyName],[LegalName],[AddressName],[Address],[AddressLine1],[AddressLine2],[AddressLine3],[AddressLine4],[AddressLine5],[City],[DomicileRegion],[DomicileRegionName],[DomicileCountry],[DomicileCountryName],[DomicileState],[DomicileStateName],[PostalCode],[Fortune500],[NAIC],[PARENT_KEY],[PROD_KEY],[STATUS_FLG],[TAX_ID],[PROD_NBR],[MarketCapital],[AnnualRevenue],[DunnandBradstreetNumber],[PhoneNumber],[FaxNumber],[SICCode],[Ticker],[AMBestRating],[BrokerFlag],[InsurerFlag],[AssuredFlag],[RSCBrokerFlag],[OriginalBrokerFlag],[CaptiveFlag],[ReassuredFlag],[ParticipantFlag],[RPIIFlag],[RPIIEffectiveFrom],[RPIIEffectiveTo],[ParentDBNumber],[ClaimantFlag],[CLM_AssuredFlag],[CLM_LossBrokerFlag],[PayeeFlag],[SettlementFlag],[TransactionBrokerFlag],[TransactionInsurerFlag],[TransactionAssuredFlag],[SL_Licence_No],[SLA_Number],[TotRevenue],[ULCarrierFlag],[EMailAddress],[Zone],[DRBrokerType],[DRBrokerDesignation],[DRPartnerType],[DRNotForProfitFlag],[BrokerCode],[lContactKey],[RoleCode] INTO #opbTemp FROM (
SELECT
	row_number() over (partition by Contact.lContactKey order by Contact.lContactKey) as [dupIndex],
	'LR' + CONVERT(VARCHAR(200),Contact.lContactKey) AS CompanyCode,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(CASE lTypeOfContactKey WHEN 2 THEN sCompanyName ELSE sContactReference END),''), 'Uncoded')) AS CompanyName,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sCompanyName),''), 'Uncoded')) AS LegalName,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sCompanyName),''), 'Uncoded')) AS AddressName,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(AD.sSingleLineFormattedAddress),''), 'Uncoded')) AS Address,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(AD.sFormattedAddress),''), 'Uncoded')) AS AddressLine1,
	'Uncoded' AS AddressLine2,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(ZCity.sCity),''), 'Uncoded')) AS AddressLine3,
	'Uncoded' AS AddressLine4,
	'Uncoded' AS AddressLine5,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(ZCity.sCity),''), 'Uncoded')) AS City,
	'-9999' AS DomicileRegion,
	'Uncoded' AS DomicileRegionName,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(ZC.sCountryCode),''), '-9999')) AS DomicileCountry,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(ZC.sCountry),''), 'Uncoded')) AS DomicileCountryName,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(Zstate.sStateCode),''), '-9999')) AS DomicileState,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(Zstate.sState),''), 'Uncoded')) AS DomicileStateName,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sPostalCode_ZIP),''), 'Uncoded')) AS PostalCode,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sFortune500),''), 'Uncoded')) AS Fortune500,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sNAICCode),''), 'Uncoded')) AS NAIC,
	'-9999' AS PARENT_KEY,
	CONVERT(VARCHAR(200),Contact.lContactKey) AS PROD_KEY,  -- 'LR' prefix not needed for bill,
	'-9999' AS STATUS_FLG,
	COALESCE(NULLIF(TRIM(sIRSNumber),''), '-9999') AS TAX_ID,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sBrokerCode),''), '-9999')) AS PROD_NBR,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sMarketCapital),''), 'Uncoded')) AS MarketCapital,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sAnnualRevenue),''), 'Uncoded')) AS AnnualRevenue,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sDunnandBradstreetNumber),''), 'Uncoded')) AS DunnandBradstreetNumber,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sPhone),''), 'Uncoded')) AS PhoneNumber,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sFax),''), 'Uncoded')) AS FaxNumber,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM('Uncoded'),''), 'Uncoded')) AS SICCode,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sTicker),''), 'Uncoded')) AS Ticker,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sAMBestRating),''), 'Uncoded')) AS AMBestRating,
	CASE WHEN TypeRole.sRoleCode = 'BKR' THEN 'Y' ELSE 'N' END AS BrokerFlag,
	'N' AS InsurerFlag,
	CASE WHEN TypeRole.sRoleCode IN ('ASD','REA') THEN 'Y' ELSE 'N' END AS AssuredFlag,
	'N' AS RSCBrokerFlag,
	CASE WHEN TypeRole.sRoleCode = 'BKR' THEN 'Y' ELSE 'N' END AS OriginalBrokerFlag,
	'N' AS CaptiveFlag,
	CASE WHEN TypeRole.sRoleCode IN ('ASD','REA') THEN 'Y' ELSE 'N' END AS ReassuredFlag,
	'N' AS ParticipantFlag,
	'N' AS RPIIFlag,
	'01/01/1900' AS RPIIEffectiveFrom,
	'01/01/1900' AS RPIIEffectiveTo,
	'-9999' AS ParentDBNumber,
	'N' AS ClaimantFlag,
	CASE WHEN TypeRole.sRoleCode IN ('ASD','REA') THEN 'Y' ELSE 'N' END AS CLM_AssuredFlag,
	CASE WHEN TypeRole.sRoleCode = 'BKR' THEN 'Y' ELSE 'N' END AS CLM_LossBrokerFlag,
	CASE WHEN TypeRole.sRoleCode = 'BKR' THEN 'Y' ELSE 'N' END AS PayeeFlag,
	'N' AS SettlementFlag,
	CASE WHEN TypeRole.sRoleCode = 'BKR' THEN 'Y' ELSE 'N' END AS TransactionBrokerFlag,
	'N' AS TransactionInsurerFlag,
	CASE WHEN TypeRole.sRoleCode IN ('ASD','REA') THEN 'Y' ELSE 'N' END AS TransactionAssuredFlag,
	'Uncoded' AS SL_Licence_No,
	'Uncoded' AS SLA_Number,
	CONVERT(VARCHAR(50),COALESCE(NULLIF(TRIM(sTotRevenue),''), 'Uncoded')) AS TotRevenue,
	'N' AS ULCarrierFlag,
	CONVERT(VARCHAR(50),COALESCE(NULLIF(TRIM(sEmail),''), 'Uncoded')) AS EMailAddress,
	CONVERT(VARCHAR(50),COALESCE(NULLIF(TRIM(sZone),''), 'Uncoded')) AS Zone,
	'Uncoded' AS DRBrokerType,
	'Uncoded' AS DRBrokerDesignation,
	'Uncoded' AS DRPartnerType,
	'Uncoded' AS DRNotForProfitFlag,
	COALESCE(Contact.sBrokerCode, 'Uncoded') AS BrokerCode,
	Contact.lContactKey AS lContactKey,
	TypeRole.sRoleCode AS RoleCode
FROM 
	SRC_LLOYDS_DB.dbo.Contact Contact
	LEFT JOIN SRC_LLOYDS_DB.dbo.ContactRole ContactRole ON ContactRole.lContactKey = Contact.lContactKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.ZoneCountry ZC ON ISNULL(Contact.lCountryKey,Contact.lContactNationalityCountryKey) = ZC.lCountryKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.Address AD ON Contact.lBillingAddressKey = AD.lAddressKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.ZoneCountry ZCAD ON AD.lZoneCountryKey = ZCAD.lCountryKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.ZoneCity ZCity ON Contact.lContactCityAddressKey = ZCity.lCityKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.ZoneState ZState ON Contact.lContactStateAddressKey = ZState.lStateKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.TypeOfRole TypeRole ON ISNULL(ContactRole.lTypeofRoleKey,Contact.lTypeofMainRoleKey) = TypeRole.lTypeOfRoleKey

WHERE TypeRole.sRoleCode IS NULL OR TypeRole.sRoleCode IN ('BKR', 'ASD', 'REA')
) theTable WHERE theTable.dupIndex = 1

INSERT INTO [openbox].[Company]
SELECT * FROM #opbTemp

DROP TABLE IF EXISTS #opbTemp


-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[Company];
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
