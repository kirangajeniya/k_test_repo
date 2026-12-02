-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_SectionDetail


CREATE PROCEDURE [openbox].[usp_load_SectionDetail]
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

-- main processing logic

DROP TABLE IF EXISTS #opbTemp
TRUNCATE TABLE [openbox].[SectionDetail]

SELECT DISTINCT
	P.PolicyCode AS PolicyCode,
	S.SectionCode AS SectionCode,
	'LSD' + CONVERT(VARCHAR(200),PS.lOriginalPolicySectionKey) AS SectionDetailCode,
	CONVERT(VARCHAR(200),COALESCE(sSectionDescription, '')) AS SectionDetailName,
	CONVERT(VARCHAR(20),P.PolicyEndorsementNumber) AS SectionDetailEndorsementNumber,
	CONVERT(VARCHAR,COALESCE(NULLIF(PS.dtSectionPeriodFrom,''), '01/01/1900'),101) AS SectionDetailEndorsementStartDate,
	CONVERT(VARCHAR,COALESCE(NULLIF(ISNULL(PS.dtCancelSectionDate,PS.dtSectionPeriodTo),''), '01/01/1900'),101) AS SectionDetailEndorsementEndDate,
	COALESCE(P.DEPT_CD, '-9999') AS ProductCode,
	COALESCE(LOB.LineOfBusinessCode, '-9999') AS LOBCode,
	
	--COALESCE(PUC.PUCCode, '-9999') AS PUCCode,
	COALESCE(P.PUCCode, '-9999') AS PUCCode,  -- 21-02-2024 Confirmation from Luke Barrett that PUC should be the same at all levels for OpenBox data

	CASE TPE.sdescription WHEN 'EXCESS' THEN 'Excess' WHEN 'PRIMARY' THEN 'Primary' ELSE TPE.sdescription END AS PLCY_SD_CAPT,
	'Uncoded' AS PLCY_SD_RECUR_FLG,
	COALESCE(P.HQ_Region, '-9999') AS PLCY_SD_FLG_5,
	COALESCE(P.HQ_Country, '-9999') AS PLCY_SD_FLG_6,
	NULL AS PLCY_SD_CONST_CD,
	COALESCE(P.HQ_Region, '-9999') AS PLCY_SD_RSK_LOC_CD, -- From parent Policy
	COALESCE(P.HQ_Country, '-9999') AS PLCY_SD_AREA_2_CD, -- From parent Policy
	COALESCE(DS.StateCode, P.HQ_State, '-9999') AS PLCY_SD_AREA_3_CD, -- OR From parent Policy
	'-9999' AS PLCY_SD_GEO_CLASS_CD,
	COALESCE(PG.SectionCode, '-9999') AS ProductGroup_SectionCode,
	P.MasterEndorsementStartDate AS Kalido_TransactionDateTime,
	0 AS CNTNT_VAL,
	0 AS CNTNT_VAL_USD,
	0 AS BI_VAL,
	0 AS BI_VAL_USD,
	0 AS CAEQ_VAL,
	0 AS CAEQ_VAL_USD,
	0 AS FL_TX_WIND_VAL,
	0 AS FL_TX_WIND_VAL_USD,
	'Uncoded' AS CA_EQ_FLG,
	'Uncoded' AS EQ_FLG,
	'Uncoded' AS FLOOD_FLG,
	'Uncoded' AS DIC_FLG,
	'Uncoded' AS MB_FLG,
	'Uncoded' AS NET_ONLY_FLG,
	NULL AS AWAC_PART_LYR,
	NULL AS FF_COMP_NM,
	0 AS FF_PLCY_NBR,
	NULL AS FF_EFF_DT,
	NULL AS FF_EXP_DT,
	NULL AS FF_PER_CLM_AMT,
	NULL AS FF_ANN_AGG,
	0 AS FF_PREM,
	NULL AS FF_PLCY_FORM,
	NULL AS DAYS_TIL_PREM_DUE,
	NULL AS EXT_RPTNG_PRD,
	CASE WHEN COALESCE(TMPOL.sTypeOfMasterPolicy,'-9999') LIKE 'MASTER%' THEN COALESCE(SC.OrigCurrencyCode,'-9999') ELSE COALESCE(LC.OrigCurrencyCode,'-9999') END AS OriginalCurrency,
	'0' AS Aggregate_Liability_Limit,  -- updated in usp_load_UpdatePolicySectionFromCoverage
	'0' AS Aggregate_Liability_PartOf,  -- needs work
	'0' AS Aggregate_Liability_Attach,  -- needs work
	'0' AS Aggregate_Liability_Defense_InOut,
	0 AS Earthquake,
	0 AS AGG_Limits_per_Location_Project,
	'0' AS AGG_Retention,
	NULL AS Aggregate_Liability_Descript_01,
	NULL AS Aggregare_Liability_Descript_02,
	NULL AS Aggregate_Liability_ExchangeRate,  -- needs work
	NULL AS AWAC_layer_ALAE,
	NULL AS UL_layer_ALAE,
	0 AS SIR_layer_ALAE,
	NULL AS AOP_Sublimit,
	NULL AS AOP_Aggregate_Limit,
	NULL AS AOP_Deductible,
	NULL AS AOP_Deduct_Type,
	NULL AS AOP__ExchangeRate,
	NULL AS AOP_PD,
	'Uncoded' AS AOP_Zone,
	NULL AS AOP_BI,
	NULL AS AOP_PER_ded,
	NULL AS AOP_Min_Deductible,
	NULL AS AOP_Max_Deductible,
	NULL AS Acct_Values_Orig,
	NULL AS Rate_Change,
	NULL AS BII_Limit,
	NULL AS BII_ExchangeRate,
	NULL AS BII_Min,
	NULL AS BII_Max,
	NULL AS Buildings_Limit,
	NULL AS Buildings_Min,
	NULL AS Buildings_Max,
	NULL AS Buildings_ExchangeRate,
	NULL AS CA_EQ_Acct_Values_Orig,
	NULL AS Reason_I_exposed_AWAC_capital,
	NULL AS Contents_Limit,
	NULL AS Contents_Min,
	NULL AS Contents_Max,
	NULL AS Contents_ExchangeRate,
	0 AS Loss_Record_5_year,
	NULL AS Pollution_Code,
	0 AS Type_of_Count,
	NULL AS Eff_Rate_Chg,
	'Uncoded' AS Industry_Class,
	'Uncoded' AS Alt_Exp_US,
	'Uncoded' AS Alt_Exp_ROW,
	0 AS Layer_Number,
	0 AS Alt_Exposure_base_units,
	'0.000000000000000' AS Flood_Occ_Limit,
	NULL AS Flood_Agg_Limit,
	NULL AS Flood_Deductible,
	'0.000000000000000' AS Flood_ExchangeRate,
	0 AS Flood_PD,
	'Uncoded' AS Flood_Zone,
	0 AS Flood_BI,
	0 AS Flood_PER_ded,
	'0.000000000000000' AS Flood_Min_Deductible,
	NULL AS Flood_Max_Deductible,
	NULL AS FL_TX_Acct_Values_Orig,
	0 AS AAL,
	NULL AS FL_TX_ExchangeRate,
	'Uncoded' AS Informational,
	'Uncoded' AS Reinstatement_Type,
	0 AS Reinstatement_Number,
	0 AS Informational_ExchangeRate,
	NULL AS Machinery_Breakdown_Sublimit,
	NULL AS Machinery_Breakdown_Aggregate_Limit,
	NULL AS Machinery_Breakdown_Deductible,
	NULL AS Machinery_Breakdown_Deduct_Type,
	NULL AS Machinery_Breakdown_PD,
	NULL AS Machinery_Breakdown_Zone,
	NULL AS Machinery_Breakdown_BI,
	NULL AS Machinery_Breakdown_PER_ded,
	NULL AS Machinery_Breakdown_Min_Deductible,
	NULL AS Machinery_Breakdown_Max_Deductible,
	NULL AS Machinery_Breakdown_ExchangeRate,
	'0' AS Occurrence_Limit,  -- needs work
	'0' AS Occurrence_PartOf,  -- needs work
	'0' AS Occurrence_Attachment,  -- needs work
	'0' AS Occurrence_ExchangeRate,  -- needs work
	'0' AS Occurrence_Defense_InOut,
	'0.000000000000000' AS OCC_Limits_per_Location_Project,
	'0.000000000000000' AS Flood,
	NULL AS DIC,
	NULL AS Premium_100_PER,
	'Uncoded' AS MB,
	NULL AS OCC_Retention,
	'0.000000000000000' AS AWAC_PER,
	NULL AS EO_PER,
	'Uncoded' AS Non_pay_Cancel,
	'0.000000000000000' AS DO_PER,
	NULL AS Other_PER,
	'0.000000000000000' AS Occurrence_Layer_Number,
	COALESCE(DS.StateCode, P.HQ_State, '-9999') AS Occurrence_Descript_01,
	NULL AS Blended_Other_Description,
	'Uncoded' AS Coverage,
	'Uncoded' AS Occurrence_Descript_02,
	'Uncoded' AS Other_Coverage,
	'0.000000000000000' AS Deductible_Limit,
	'0.000000000000000' AS Deductible_Min,
	'0.000000000000000' AS Deductible_Max,
	NULL AS Deductible_ExchangeRate,
	NULL AS Property_Damage_Acct_Values_Orig,
	0 AS Average_Rates,
	NULL AS Property_Damage_ExchangeRate,
	NULL AS Prem_Adjustment_Frequency,
	'0.000000000000000' AS Quake_Occ_Limit,
	'0.000000000000000' AS Quake_Agg_Limit,
	'0.000000000000000' AS Quake_Deductible,
	'0.000000000000000' AS Quake_ExchangeRate,
	0 AS Quake_PD,
	'Uncoded' AS Quake_Zone,
	0 AS Quake_BI,
	'0.000000000000000' AS Quake_PER_ded,
	'0.000000000000000' AS Quake_Min_Deductible,
	'0.000000000000000' AS Quake_Max_Deductible,
	'0.000000000000000' AS Per_Occurrence_Retention,
	'0.000000000000000' AS Aggregate_Retention,
	'0.000000000000000' AS Retention_ExchangeRate,
	0 AS Retention_Defense_InOut,
	0 AS RET_Limits_per_Location_Project,
	'0.000000000000000' AS Reinsurance_Limit,
	'0.000000000000000' AS Reinsurance_Deductible,
	'0.000000000000000' AS Reinsurance_ExchangeRate,
	'0.000000000000000' AS SelfInsuredRetention_Limit,
	'0.000000000000000' AS SIR_Trigger,
	'0.000000000000000' AS SIR_ExchangeRate,
	'Uncoded' AS SIR_Descript_01,
	NULL AS SIR_Descript_02,
	NULL AS Aggregate_Sublimit_Amount,
	'0.000000000000000' AS Aggregate_Sublimit_ExchangeRate,
	'0.000000000000000' AS Aggregate_Sublimit_Part_of,
	NULL AS Aggregate_Sublimit_Attachment,
	NULL AS Aggregate_Sublimit_Defense_InOut,
	NULL AS AGG_SUB_Limits_per_Location_Project,
	NULL AS Non_Terrorism_Premium_100,
	NULL AS AWAC_non_Terrorism_Premium,
	NULL AS Terr_Prem_100,
	NULL AS Terr_ExchangeRate,
	'0.000000000000000' AS AWAC_Terr_Prem,
	'0.000000000000000' AS TIV,
	'0.000000000000000' AS TIV_ExchangeRate,
	0 AS Account_Description,
	NULL AS Total_AWAC_G_Lim,
	CONVERT(VARCHAR(20),COALESCE(SectionSum.WRITTEN_PREMIUM_ORIG_CENTPERCENT, '0')) AS Total_100_prem,
	NULL AS Gross_Limit_USD,
	CONVERT(VARCHAR(25),COALESCE(SectionSum.WRITTEN_PREMIUM_USD_CENTPERCENT, '0')) AS Total_100_Prem_USD,
	CONVERT(VARCHAR(25),COALESCE(SectionSum.WRITTEN_PREMIUM_ORIG, '0')) AS Total_AWAC_Prem_Orig,
	CONVERT(VARCHAR(25),COALESCE(SectionSum.WRITTEN_PREMIUM_USD, '0')) AS Total_AWAC_Prem_USD,
	'0.000000000000000' AS Total_No_of_layers,
	NULL AS AWAC_Per_Total,  -- updated in usp_load_UpdatePolicySectionFromCoverage
	NULL AS Wind_Occ_Limit,
	NULL AS Wind_Agg_Limit,
	NULL AS Wind_Deductible,
	NULL AS Wind_PD,
	'Uncoded' AS Wind_Zone,
	NULL AS Wind_BI,
	NULL AS Wind_Per_ded,
	NULL AS Wind_Min_Deductible,
	NULL AS Wind_Max_Deductible,
	NULL AS Wind_ExchangeRate,
	NULL AS ExtraExpense,
	NULL AS ExtraExpense_ExchangeRate,
	NULL AS NYFTZ,
	1 AS source_key,
	P.lPolicyKey AS lPolicyKey,
	PS.lPolicySectionKey AS lPolicySectionKey,
	PS.lOriginalPolicySectionKey AS lOriginalPolicySectionKey,
	SUBSTRING(P.MasterEndorsementStartDate,7,4) + 'M' + SUBSTRING(P.MasterEndorsementStartDate,1,2) + 'D' + SUBSTRING(P.MasterEndorsementStartDate,4,2) AS Written_Premium_Update_Day_,
	S.SectionStatus AS SectionStatus
	INTO #opbTemp
FROM 
	EDW_Staging.openbox.Policy P
	JOIN SRC_LLOYDS_DB.dbo.PolicySection PS	ON PS.lPolicyActivityKey = P.lPolicyActivityKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON PS.lPolicyActivityKey = PA.lPolicyActivityKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.TypeOfPrimaryExcess TPE ON PA.lPrimaryExcessKey = TPE.lTypeOfPrimaryExcessKey
	JOIN EDW_Staging.openbox.Section S ON S.lPolicySectionKey = PS.lPolicySectionKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.PolicyFolder PF ON PF.lPolicyFolderKey = P.lPolicyFolderKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.TypeOfMasterPolicy TMPOL ON TMPOL.lTypeOfMasterPolicyKey = PF.lTypeOfMasterPolicyKey
	LEFT JOIN EDW_Staging.openbox.Product PR ON PS.lTypeOfReportingLayerKey = PR.lTypeOfReportingLayerKey
	LEFT JOIN EDW_Staging.openbox.ProductGroup PG ON  PS.lTypeOfSectionKey = PG.lTypeOfSectionKey AND PS.lSubdivisionKey = PG.lSubdivisionKey
	LEFT JOIN EDW_Staging.openbox.LineOfBusiness LOB ON PS.lTypeOfSectionKey = LOB.lTypeOfSectionKey
	--LEFT JOIN EDW_Staging.openbox.PUC PUC ON PS.lTypeOfOccupancyKey = PUC.lTypeOfOccupancyKey
	LEFT JOIN EDW_Staging.openbox.OriginalCurrency LC ON PS.lPSLimitCcyKey = LC.lCurrencyKey
	LEFT JOIN EDW_Staging.openbox.OriginalCurrency SC ON PS.lPolicySectionCurrencyKey = SC.lCurrencyKey
	LEFT JOIN EDW_Staging.openbox.DomicileState DS ON PS.lStateKey = DS.lStateKey
	LEFT JOIN (
		SELECT PS.lPolicySectionKey,
			WRITTEN_PREMIUM_ORIG                        = SUM(CASE WHEN SD.SectionStatus='VOID' OR SD.SectionStatus LIKE 'Quote%' OR SD.SectionStatus ='Declined'THEN 0 ELSE CAST(((ISNULL(PS.dActualSignedLinePC, PS.dActualEstimatedLinePC)/100)  * (COALESCE(PL.dTotalRatedPremium100,0))) AS DECIMAL(22,2)) END),
			WRITTEN_PREMIUM_USD                         = SUM(CASE WHEN SD.SectionStatus='VOID' OR SD.SectionStatus LIKE 'Quote%' OR SD.SectionStatus ='Declined'THEN 0  ELSE CAST(((ISNULL(PS.dActualSignedLinePC, PS.dActualEstimatedLinePC)/(PL.dLiabilityPremiumROE*100))  * (COALESCE(PL.dTotalRatedPremium100,0))) AS DECIMAL(22,2)) END),
			WRITTEN_PREMIUM_ORIG_CENTPERCENT            = SUM(CASE WHEN SD.SectionStatus='VOID' OR SD.SectionStatus LIKE 'Quote%' OR SD.SectionStatus ='Declined'THEN 0  ELSE CAST(((COALESCE(PL.dTotalRatedPremium100,0))) AS DECIMAL(22,2)) END),
			WRITTEN_PREMIUM_USD_CENTPERCENT             = SUM(CASE WHEN SD.SectionStatus='VOID' OR SD.SectionStatus LIKE 'Quote%' OR SD.SectionStatus ='Declined'THEN 0  ELSE CAST(((1/PL.dLiabilityPremiumROE)  * (COALESCE(PL.dTotalRatedPremium100,0))) AS DECIMAL(22,2)) END)
		FROM EDW_Staging.openbox.Section SD
			INNER JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON SD.lPolicySectionKey = PS.lPolicySectionKey
			INNER JOIN SRC_LLOYDS_DB.dbo.PolicyLiability PL ON PL.lPolicySectionKey = SD.lPolicySectionKey
			INNER JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON PA.lPolicyActivityKey = PS.lPolicyActivityKey
		GROUP BY PS.lPolicySectionKey
	) SectionSum ON PS.lPolicySectionKey = SectionSum.lPolicySectionKey

	-----------------------------------------------------------------------------------------------
	--- TIV UPDATE moved here from SRC_LLOYDS_DB.SSIS.usp_Load_ATT_EDW as part of OB EDW2
	-----------------------------------------------------------------------------------------------

    UPDATE  tmp
    SET     TIV_ExchangeRate = CAST(CASE ob.TIVROE WHEN 0.0 THEN 0.0 ELSE CAST(1.0/ob.TIVROE AS NUMERIC(18,7)) END AS varchar(20)),
            TIV = CAST(ISNULL(ob.TIVOrig, '0.000000000000000') AS varchar(20))
	-- select mpd.PLCY_NBR,mpd.PLCY_SECT_DET,sd.be_id,TIV,TIV_EXCH_RT,mpd.MSTR_PLCY_CD_2,sd.MSTR_PLCY_CD , ob.TIVOrig, ob.TIVROE,sd.start_date,PLCY_SECT_DET_CD ,mpd.MSTR_PLCY_CD,sd.MSTR_PLCY_CD
    FROM    #opbTemp tmp
            INNER JOIN ( SELECT DISTINCT
                                p.sPolicyReference AS PLCY_NBR ,
								PS.lPolicySectionKey,
                                TIVCCY = C.SCCY ,
                                TIVROE = dTreatyProRataAccountROE ,
                                TIVOrig = NTSITIV ,
                                TIVUSD = NTSITIV
                                / dTreatyProRataAccountROE
                            FROM   SRC_LLOYDS_DB.dbo.PolicySection PS
                                JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON PA.lPolicyActivityKey = PS.lPolicyActivityKey
                                JOIN SRC_LLOYDS_DB.dbo.Policy P ON P.lActivePolicyActivityKey = PA.lPolicyActivityKey
                                LEFT JOIN SRC_LLOYDS_DB.dbo.Currency C ON C.LCURRENCYKEY = PS.lTreatyProRataAccountCurrencyKey
                            WHERE  C.SCCY IS NOT NULL
                        ) ob ON ob.lPolicySectionKey = tmp.lPolicySectionKey
    WHERE   1 = 1
            AND ( ob.TIVOrig IS NOT NULL
                    OR ob.TIVROE IS NOT NULL
                )

INSERT INTO [openbox].[SectionDetail]
SELECT * FROM #opbTemp

DROP TABLE IF EXISTS #opbTemp


-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[SectionDetail];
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
