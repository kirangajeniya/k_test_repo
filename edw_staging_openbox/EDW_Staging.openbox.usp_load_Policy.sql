-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_Policy


CREATE PROCEDURE [openbox].[usp_load_Policy]
AS

/*************************************************************************************************
**
** 2023/Q4 Openbox DevTeam - Brent Dej, Robert McGonigle, Vladimir Savchuk, Vsevolod Posviatenko
**
**  12/19/2023	  Robert McGonigle    Moved SD-249673 'Set Maintenance Period' change here from 
**                                    SRC_LLOYDS_DB.SSIS.usp_LLYDS_Load_ATT_EDW - which is no longer
**                                    executed since OB EDW2 integration.
**	2024/04/26	  Colin Daley	      SD-262914 adding reason codes
**  08/20/2024	  CDA				  SD-300187 Change LastUpdateDefault from Uncoded to 01/01/1900
**	08/27/2024    Seva Posviatenko	  SD-188390  Assumed/Direct flag fix
**  06/26/2025	  Robert McGonigle    SD-350427 Added LESL and LESB branches.
**  07/17/2025	  Robert McGonigle    DENG-149 Prevent NULLs in POLICYSUBPRODUCT field. 
**************************************************************************************************/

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
TRUNCATE TABLE [openbox].[Policy]

SELECT
	'L' + CONVERT(VARCHAR(100),PO.lPolicyKey) AS PolicyCode,
	--CONVERT(VARCHAR(200),COALESCE(TRIM(PF.sName), '')) AS PolicyName,
	CONVERT(VARCHAR(200),TRIM(ISNULL(PF.sName, ''))) AS PolicyName,
	CONVERT(VARCHAR(10),COALESCE(RIGHT(('00' + PA.nVersion ),3), '000')) AS PolicyEndorsementNumber,
	CONVERT(VARCHAR,COALESCE(NULLIF(PA.dtVersionFrom,''), '01/01/1900'),101) AS MasterEndorsementStartDate,
	CONVERT(VARCHAR,COALESCE(NULLIF(ISNULL(PA.dtCancel,PA.dtVersionTo),''), '01/01/1900'),101) AS MasterEndorsementEndDate,
	CONVERT(VARCHAR,COALESCE(NULLIF(PA.dtVersionFrom,''), '01/01/1900'),101) AS Kalido_TransactionDateTime,
	PO.sPolicyReference AS PolicyReferenceID,
	--CONVERT(VARCHAR(100),COALESCE(PNR.sPolicyReference, '')) AS PolicyRenewalOf,
	PNR.sPolicyReference AS PolicyRenewalOf,
	COALESCE(AR.LastUpdatedDate, '01/01/1900') AS LastUpdatedDate,
	'0.000000' AS AWAC_Percent_Share,
	COALESCE(PD.Commission_Percent, '0') AS Commission_Percent,
	PA.lCancellationReasonKey AS ReasonCode,
	'-9999' AS CancellationTermsCode,
	COALESCE(PR.ProductCode, '-9999') AS ProductCode,
	CONVERT(VARCHAR(200),COALESCE(DATEDIFF(MONTH, PO.dtPeriodFrom, PO.dtPeriodTo), '-9999')) AS PolicyTermCode,
	COALESCE(PFRM.PolicyFormCode, '-9999') AS PolicyFormCode,
	--COALESCE(BR.BranchCode, 'LLY') AS BranchCode,

  CASE 
    WHEN ISNULL(NULLIF((CAST(br.BranchCode AS VARCHAR(10))), ''), 'LLY') IN ('LONDONRI', 'DUBLIN') THEN 'LLY'
    ELSE COALESCE((CAST(br.BranchCode AS VARCHAR(10))), 'LLY') END AS BranchCode,
	--CASE PFRM.PolicyFormCode  WHEN 'LRF' THEN 'OCC' ELSE 'CM' END AS PolicyCoverageTypeCode,
	CASE PS.lTypeOfPeriodKey  WHEN 10 /*FOLLOW FROM OCCURRANCE*/ THEN 'OCC' ELSE 'CM' END AS PolicyCoverageTypeCode,
	'1' AS InwardOutwardCode,
	CONVERT(VARCHAR(20),COALESCE(CASE ISNULL(PR.lTypeOfProductGroupKey, 0) WHEN 0 THEN '-9999' WHEN 1 THEN 'CAS' ELSE 'PRO' END, PT.PolicyTypeCode)) AS ProductGroup_PolicyTypeCode,
	PT.PolicyTypeCode AS PolicyTypeCode,
	CASE WHEN PO.lPolicyKey <> PO.lRenewalPolicyKey AND PO.lRenewalPolicyKey IS NOT NULL THEN '2' /*RENEW*/ ELSE '1' /*NEW*/ END AS NewRenewalCode,
	'01' AS InstallmentFrequencyCode,
	'LR' + CONVERT(VARCHAR(20),ESM.lEntitystatememberKey) AS PolicyStatusCode,
	CASE WHEN ESM.sEntitySTateMember = 'Quoted' THEN '2' ELSE '1' END AS PolicyRecordTypeCode,
	COALESCE(DC.CountryCode, '-9999') AS CountryOfOriginCode,
	'-9999' AS NoOfInstallmentsCode,
	COALESCE(UW.UnderwriterCode, '-9999') AS Employee_UnderwriterCode,
	'-9999' AS Employee_UACode,
	COALESCE(BC.BrokerContactCode, '-9999') AS BrokerContact_BrokerCode,
	'-9999' AS BrokerContact_OrigBrokerCode,
	CP_BRO.CompanyCode AS Company_BrokerCode,
	'AWAL' AS Company_InsuredCode,
	COALESCE(CP_AC.CompanyCode, '-9999') AS Company_AssuredCode,
	COALESCE(CP_RA.CompanyCode, '-9999') AS Company_ReAssuredCode,
	'-9999' AS Company_RSCBrokerCode,
	'-9999' AS Company_OriginatingBrokerCode,
	'-9999' AS CompanyCaptiveCode,
	COALESCE(LOB.LineOfBusinessCode, '-9999') AS LOBCode,
	CONVERT(VARCHAR,COALESCE(NULLIF(PO.dtPeriodFrom,''), '01/01/1900'),101) AS PolicyInceptionDate,
	CONVERT(VARCHAR,COALESCE(NULLIF(PO.dtPeriodTo,''), '01/01/1900'),101) AS PolicyExpiryDate,
	CONVERT(VARCHAR,COALESCE(NULLIF(PO.dtDateWritten,''), '01/01/1900'),101) AS PolicyWrittenDate,
	PO.nYearOfAccount AS UnderwritingYear,
	'1' AS PolicyInternalStatusCode,
	CASE WHEN PO.lPolicyKey <> PO.lRenewalPolicyKey AND PO.lRenewalPolicyKey IS NOT NULL THEN 'Y' ELSE 'N' END AS PLCY_RENEW_BUS_CD,
	CASE WHEN PA.bdirectindicator = 0 THEN 'A' ELSE 'D' END AS PLCY_ASSMD_DIRECT_CD,
	COALESCE(DEP.DEPT_CD, '-9999') AS DEPT_CD,
	'0' AS SKELETON_CD,
	CASE WHEN ESM.sEntitySTateMember = 'Quoted' THEN '2' ELSE '1' END AS AUTH_CD,
	CONVERT(VARCHAR,COALESCE(NULLIF(PF.dtEnquiryRecievedDate,''), '01/01/1900'),101) AS DateRecieved,
	CONVERT(VARCHAR,COALESCE(NULLIF(PA.dtWrittenDate,''), '01/01/1900'),101) AS BoundDate,
	CONVERT(VARCHAR,COALESCE(NULLIF(PF.dtQuoteInceptionDate,''), '01/01/1900'),101) AS DateQuoted,
	'01/01/1900' AS PendingLitDate,
	COALESCE(LOB.LineOfBusinessCode, '-9999') AS LineOfBusinessCode,
	COALESCE(PUC.PUCCode, '-9999') AS PUCCode,
	COALESCE(PG.SectionCode, '-9999') AS SectionCode,
	NULL AS FET_Percent,
	NULL AS Other_Percent,
	NULL AS Tax_Percent,
	PD.Comm_Percent AS Comm_Percent,
	NULL AS RSC_Comm_Percent,
	NULL AS RI_Override_Percent,
	NULL AS IPT_Tax_Flat_Amount,
	CONVERT(VARCHAR(5),COALESCE(CP_AC.DomicileState, 'Uncoded')) AS HQ_State,
	CONVERT(VARCHAR(5),COALESCE(DC.CountryCode, 'Uncoded')) AS HQ_Country,
	CONVERT(VARCHAR(5),COALESCE(DR.RegionCode, 'Uncoded')) AS HQ_Region,
	'Uncoded' AS LossAdjusterCode,
	NULL AS AdmittedFlag,
	0 AS ICP,
	'Uncoded' AS ICP_FLAG,
	'International' AS USBusType,
	'I' AS USBusTypeFlag,
	NULL AS CountType,
	NULL AS CountAmount,
	NULL AS ADRLevel,
	NULL AS PGM_RevenuePerPolicy,
	NULL AS PGM_PrimaryClass,
	NULL AS PGM_SecondaryClass,
	'OPENBOX' AS PolicySource,
	CAST(NULL AS varchar(200)) AS PolicySubProduct,
	NULL AS DRPrimaryExcess,
	NULL AS DRPublicFlag,
	NULL AS DRReinsuranceOnly,
	NULL AS DRSubDefenseIVO,
	NULL AS DRSource,
	NULL AS DRSubprogram,
	NULL AS DRTypeOfOrg,
	NULL AS DRTypeOfOrgID,
	NULL AS DRSideADIC,
	NULL AS DRASPN,
	NULL AS DRCoreCraft,
	NULL AS DRGoalGroup,
	NULL AS DRPlanGroup,
	NULL AS DRLineOfBusiness,
	NULL AS DRLeadGroup,
	NULL AS DRStatusComments,
	NULL AS DRSubmissionID,
	CAST(NULL AS varchar(200)) AS PGM_ProgramManager,
	NULL AS AggregateDeductibleFlag,
	NULL AS AggregateAmount,
	NULL AS MaintenanceDeductible,
	NULL AS NumLawyers,
	NULL AS RenewalNotMatchExpiry,
	1 AS source_key,
	CAST(NULL AS DATETIME) AS Exp_Date_Gen_Warranties,
	PO.lPolicyKey AS lPolicyKey,
	PO.lPolicyFolderKey AS lPolicyFolderKey,
	PA.lPolicyActivityKey AS lPolicyActivityKey,
	PS.lPolicySectionKey AS lPolicySectionKey,
	PO.lRenewalPolicyKey AS lRenewalPolicyKey,
	PO.lPolicyAccountContactKey AS lPolicyAccountContactKey,
	PA.lOriginalInsuredContactKey AS lInsuredContactKey,
	PA.lTypeOfOccupancyKey AS lTypeOfOccupancyKey,
	PA.lActivitySubdivisionKey AS lSubDivisionKey,
	PA.lDomicileOfAssuredKey AS lDomicileOfAssuredKey,
	PA.lUnderwriterContactKey AS lUnderwriterContactKey,
	PS.lTypeOfSectionKey AS lTypeOfSectionKey,
	PA.lReassuredContactKey AS lReassuredContactKey,
	PS.lTypeOfCoverageKey AS lTypeOfCoverageKey,
	PS.lTypeOfPeriodKey AS lTypeOfPeriodKey,
	PA.lBrokerLiaisonKey AS lBrokerLiaisonKey,
	PA.lTypeOfOffice AS lTypeOfOffice,
	PA.lBrokerContactKey AS lBrokerContactKey,
	PA.lTypeOfReportingLayerKey AS lTypeOfReportingLayerKey,
	PA.lTypeOfClientMOPKey AS lTypeOfClientMOPKey

    -- Added for OB EDW2 RMG 27/09/2023
	,CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_LIMIT],
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_CURR_CD],	
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_EXCESS],
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_EXPOSURE],
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_DEDUCTIBLE],
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_LIMIT_EXCH_RATE],
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_LIMIT_USD],
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_EXCESS_USD],
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_EXPOSURE_USD],
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [PLCY_DEDUCTIBLE_USD]

    ,CONVERT(VARCHAR(50), COALESCE(Leader1.sBrokerCode, '-9999')) AS LloydsLeader1Code ,
    CONVERT(VARCHAR(200), COALESCE(Leader1.sContactReference, 'Uncoded')) AS LloydsLeader1Desc ,
    CONVERT(VARCHAR(50), COALESCE(Leader2.sBrokerCode, '-9999')) AS LloydsLeader2Code ,
    CONVERT(VARCHAR(200), COALESCE(Leader2.sContactReference, 'Uncoded')) AS LloydsLeader2Desc,
	CAST(NULL AS [varchar](16)) COLLATE SQL_Latin1_General_CP1_CI_AS AS [ACTUARIAL_LOB],
	CAST(NULL AS DECIMAL(6,2)) AS MaintenancePeriod
	
	INTO #opbTemp
FROM 
	SRC_LLOYDS_DB.dbo.Policy PO
	LEFT JOIN SRC_LLOYDS_DB.dbo.Policy PNR ON PO.lRenewalPolicyKey = PNR.lPolicyKey
	INNER JOIN SRC_LLOYDS_DB.dbo.PolicyFolder PF ON PF.lPolicyFolderKey = PO.lPolicyFolderKey
	INNER JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON PO.lActivePolicyActivityKey = PA.lPolicyActivityKey
	INNER JOIN ( SELECT LPolicySectionKey,
											lPolicyActivitykey,
											lTypeOfSectionKey,
											lPSTypeOfPeriodKey AS lTypeOfPeriodKey,
											lTypeOfCoverageKey,
											lTypeOfReportingLayerKey,
											ROW_NUMBER() OVER ( PARTITION BY lpolicyActivitykey ORDER BY nSequence ASC ) AS SectionRowNum
									FROM   SRC_LLOYDS_DB.dbo.PolicySection PS
							) PS ON PA.lPolicyActivityKey = PS.lpolicyActivitykey
	INNER JOIN SRC_LLOYDS_DB.dbo.EntityInstanceStates EIS ON EIS.lInstanceKey = PO.lActivePolicyActivityKey
	INNER JOIN SRC_LLOYDS_DB.dbo.EntitystateMembers ESM ON ESM.lEntitystatememberKey = EIS.LentitySTateMemberkey
	JOIN EDW_Staging.openbox.Product PR ON PA.lTypeOfReportingLayerKey = PR.lTypeOfReportingLayerKey
	LEFT JOIN 
	(
		SELECT PF.lPolicyFolderKey,CONVERT(VARCHAR(100),SUM(ISNULL(dDeductionPC,0))) AS Commission_Percent,CONVERT(VARCHAR(100), SUM(ISNULL(dDeductionPC,0)))  AS  Comm_Percent   
		FROM SRC_LLOYDS_DB.dbo.PolicyFolder PF  
			LEFT JOIN SRC_LLOYDS_DB.dbo.PolicyDeduction PD on PD.lPolicyFolderKey = PF.lPolicyFolderKey 
			LEFT JOIN SRC_LLOYDS_DB.dbo.TypeofDeduction TD on TD.lTypeofDeductionkey = PD.lTypeofDeductionkey  
		WHERE 1 =1 
			AND PF.lActivePolicyActivitykey =  PD.lPolicyActivitykey -- For latest Version, no double Counting   
			AND PF.lActivePolicykey = PD.lPolicyKey -- For latest Year of Account
			AND TD.sDeduction like '%Commission%'
		GROUP BY
			PF.lPolicyFolderKey
	) PD ON PD.lPolicyFolderKey = PO.lPolicyFolderKey 
	LEFT JOIN 
	(
		SELECT 
			AR.lAuditRowsKey, -- PRIMARY KEY
			CONVERT(VARCHAR(200), AH.dtDateAmended, 101) AS LastUpdatedDate, -- DATE AMMENDEED
			AH.lEditMode, -- CHANGE TYPES
			AR.lChangeType,
			ISNULL(SU.sFullName, sname) As sSecurityUserName,
			PA.lPolicyActivityKey,
			ROW_NUMBER() OVER (PARTITION BY PA.lPolicyActivityKey ORDER BY PA.lPolicyActivityKey DESC) AS row_number
		FROM SRC_LLOYDS_DB.dbo.AuditRows AR
			INNER JOIN SRC_LLOYDS_DB.dbo.AuditHeader AH ON AR.lAuditHeaderKey = AH.lAuditHeaderKey
			LEFT JOIN  SRC_LLOYDS_DB.dbo.vSecurityUsers SU ON SU.lSecurityUserKey = AH.lSecurityUserKey
			INNER JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA on PA.lPolicyActivityKey = AR.lAuditObjectInstanceKey
		WHERE
			AR.lAuditObjectKey = (select lentitykey from SRC_LLOYDS_DB.dbo.entity where stable = 'PolicyActivity') AND --614
			AH.nAuditObject = 1 -- LEAVE HARDCODED TO 1 WHICH IS TABLE, WE ALSO AUDIT METADATA CHANGE WHICH YOU WILL NOT BE CONCERNED WITH			
	) AR ON AR.lPolicyActivityKey = PA.lPolicyActivityKey AND AR.row_number = 1
	LEFT JOIN EDW_Staging.openbox.PUC ON PUC.lTypeOfOccupancyKey = PA.lTypeOfOccupancyKey
	LEFT JOIN EDW_Staging.openbox.PolicyForm PFRM ON PFRM.lTypeOfPolicyFormsKey = PA.lTypeofPolicyFormsKey
	LEFT JOIN EDW_Staging.openbox.Branch BR ON BR.lTypeOfOfficeKey = PA.lTypeOfOffice
	LEFT JOIN EDW_Staging.openbox.LineOfBusiness LOB ON LOB.lTypeOfSectionKey = PS.lTypeOfSectionKey
	LEFT JOIN EDW_Staging.openbox.Department DEP ON DEP.lSubDivisionKey = PA.lActivitySubdivisionKey
	LEFT JOIN EDW_Staging.openbox.Underwriter UW ON UW.lContactKey = PA.lUnderwriterContactKey
	LEFT JOIN EDW_Staging.openbox.Company CP_BRO ON CP_BRO.lContactKey = PA.lBrokerContactKey
	LEFT JOIN EDW_Staging.openbox.Company CP_AC ON CP_AC.lContactKey = PA.lOriginalInsuredContactKey
	LEFT JOIN EDW_Staging.openbox.Company CP_RA ON CP_RA.lContactKey = PA.lReassuredContactKey
	LEFT JOIN EDW_Staging.openbox.PolicyType PT ON PT.lClientMOPKey = PA.lTypeofClientMOPKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.Typeofreportinglayer tor ON tor.lTypeofreportinglayerkey= PS.lTypeOfReportingLayerKey
	LEFT JOIN EDW_Staging.openbox.ProductGroup PG ON PG.lSubDivisionKey = PA.lActivitySubdivisionKey AND PG.lTypeOfSectionKey = PS.lTypeOfSectionKey AND PG.lTypeOfProductGroupKey = tor.lTypeOfProductGroupKey
	LEFT JOIN EDW_Staging.openbox.BrokerContact BC ON BC.lContactLiaisonKey = PA.lBrokerLiaisonKey
	LEFT JOIN EDW_Staging.openbox.DomicileCountry DC ON DC.lCountryKey = PA.lDomicileOfAssuredKey
	LEFT JOIN 
	(
		SELECT *, ROW_NUMBER() OVER (PARTITION BY lCountryKey ORDER BY lCountryKey, lRegionKey) AS row_number
		FROM SRC_LLOYDS_DB.dbo.RegionObject
	) RO ON RO.lCountryKey = PA.lDomicileOfAssuredKey AND RO.row_number = 1
	LEFT JOIN EDW_Staging.openbox.DomicileRegion DR ON DR.lRegionKey = RO.lRegionKey
    LEFT JOIN SRC_LLOYDS_DB.dbo.Contact Leader1 ON PA.lLeaderContactKey = Leader1.lContactKey
    LEFT JOIN SRC_LLOYDS_DB.dbo.Contact Leader2 ON PA.lLeader2ContactKey = Leader2.lContactKey

WHERE 
	EIS.lEntitykey = 611 AND -- Filter out the reinsurance policies
	PR.ProductCode <> 'ANY' AND
	( SectionRowNum = 1 OR SectionRowNum IS NULL )


INSERT INTO [openbox].[Policy]
SELECT * FROM #opbTemp

DROP TABLE IF EXISTS #opbTemp

-- UPDATE COMMISSION FOR 'Gross Brokerage'
DROP TABLE IF EXISTS #COMM_P

SELECT 
    policy_reference ,
    d.DeductionPC,
	ROW_NUMBER() OVER (PARTITION BY p.policy_reference ORDER BY d.lPolicyLiabilityDeductionKey DESC) AS row_number
	INTO #COMM_P
FROM   insight.mapping.policies p
    INNER JOIN insight.mapping.policy_section_details psd ON psd.policy_mapping_key = p.policy_mapping_key
    INNER JOIN insight.mapping.openbox_underwriting_transactions o ON o.policy_section_detail_mapping_key = psd.policy_section_detail_mapping_key
    INNER JOIN SRC_LLOYDS_DB.dbo.PolicyLiabilityDeduction d ON o.deduction_external_key = d.lPolicyLiabilityDeductionKey
WHERE  psd.end_day_key IS NULL
    AND o.end_day_key IS NULL 
    AND d.lTypeOfDeductionKey = 19 -- 'Gross Brokerage'

UPDATE P
SET	
	Commission_Percent = DeductionPC,
	Comm_Percent = DeductionPC
FROM EDW_Staging.openbox.Policy P
	INNER JOIN #COMM_P AS a ON P.PolicyReferenceID = a.policy_reference COLLATE database_default AND a.row_number = 1

DROP TABLE IF EXISTS #COMM_P

--------------------------------------
--PLCY_LIMIT stuff
-----------------------------------------

--SELECT * FROM ##PLCY_LIMIT WHERE PolicyLimitExchangeRate = 0

IF EXISTS ( SELECT  *
            FROM    tempdb.dbo.sysobjects
            WHERE   id = OBJECT_ID('tempdb.dbo.#PLCY_LIMIT') )
    DROP TABLE #PLCY_LIMIT;

SELECT  lPolicySectionKey,
dlimit AS PolicyLimit,
dLimitROE AS PolicyLimitExchangeRate,
CAST((dLimit/ CASE dLimitROE WHEN 0 THEN 1 ELSE dLimitROE END) AS NUMERIC(20,0)) AS PolictLimitUSD,
lSLLimitCcyKey,
dExcessOf AS PolicyExcess,
CAST((dExcessOf/CASE dLimitROE WHEN 0 THEN 1 ELSE dLimitROE END) AS NUMERIC(20,0)) AS PolicyExcessUSD,
dExposureT AS PolicyExposure,
CAST((dExposureT/CASE dLimitROE WHEN 0 THEN 1 ELSE dLimitROE END) AS NUMERIC(20,0)) AS PolicyExposureUSD,
dDeductible AS PolicyDeductible,
CAST((dDeductible/CASE dLimitROE WHEN 0 THEN 1 ELSE dLimitROE END) AS NUMERIC(20,0)) AS PolicyDeductibleUSD
INTO #PLCY_LIMIT
FROM

(
	SELECT lPolicySectionKey,dlimit,dLimitROE,lSLLimitCcyKey,dExcessOf,dExposureT,dDeductible,ROW_NUMBER() OVER (PARTITION BY lPolicySectionKey ORDER BY dLimit DESC) AS RowNum   
	FROM SRC_LLoyds_DB.dbo.PolicySectionLimit PSL
	INNER JOIN SRC_LLOYDS_DB.dbo.Typeoflimitbasis TOL
	ON PSL.lSLTypeOfLimitBasisKey=TOL.lTypeOfLimitBasisKey
	WHERE TOL.scode='RPL'

)u
WHERE RowNum=1

UNION ALL

SELECT  lPolicySectionKey,
ISNULL(dlimit,0) AS PolicyLimit,
ISNULL(dLimitROE,0) AS PolicyLimitExchangeRate,
ISNULL(CAST((dLimit/CASE dLimitROE WHEN 0 THEN 1 ELSE dLimitROE END) AS NUMERIC(20,0)),0) AS PolictLimitUSD,
lSLLimitCcyKey,
ISNULL(dExcessOf,0) AS PolicyExcess,
ISNULL(CAST((dExcessOf/CASE dLimitROE WHEN 0 THEN 1 ELSE dLimitROE END) AS NUMERIC(20,0)),0) AS PolicyExcessUSD,
ISNULL(dExposureT,0) AS PolicyExposure,
ISNULL(CAST((dExposureT/CASE dLimitROE WHEN 0 THEN 1 ELSE dLimitROE END) AS NUMERIC(20,0)),0) AS PolicyExposureUSD,
ISNULL(dDeductible,0) AS PolicyDeductible,
ISNULL(CAST((dDeductible/CASE dLimitROE WHEN 0 THEN 1 ELSE dLimitROE END) AS NUMERIC(20,0)),0) AS PolicyDeductibleUSD
FROM

(

	SELECT lPolicySectionKey,dlimit,dLimitROE,lSLLimitCcyKey,dExcessOf,dExposureT,dDeductible,ROW_NUMBER() OVER (PARTITION BY lPolicySectionKey ORDER BY dLimit DESC) AS RowNum 
	FROM SRC_LLoyds_DB.dbo.PolicySectionLimit PSL
	WHERE NOT EXISTS
					(
						SELECT 1 FROM SRC_LLoyds_DB.dbo.PolicySectionLimit PSL1
						INNER JOIN SRC_LLOYDS_DB.dbo.Typeoflimitbasis TOL1
						ON PSL1.lSLTypeOfLimitBasisKey=TOL1.lTypeOfLimitBasisKey
						WHERE PSL.lPolicySectionKey=PSL1.lPolicySectionKey
						AND TOL1.scode='RPL'
					)
	AND bIncludeinMaxExposure = -1

)v
WHERE RowNum=1

-- SELECT * FROM #PLCY_LIMIT WHERE lPolicySectionKey = 15671

UPDATE pol
SET 
	[PLCY_LIMIT] = CAST(ls.PolicyLimit AS varchar(16)),
	[PLCY_CURR_CD] = CAST(curr.OrigCurrencyCode AS varchar(16)),
	[PLCY_EXCESS] = CAST(ls.PolicyExcess AS varchar(16)),
	[PLCY_EXPOSURE] = CAST(ls.PolicyExposure AS varchar(16)),
	[PLCY_DEDUCTIBLE] = CAST(ls.PolicyDeductible AS varchar(16)),
	[PLCY_LIMIT_EXCH_RATE] = CAST(ls.PolicyLimitExchangeRate AS varchar(16)),
	[PLCY_LIMIT_USD] = CAST(ls.PolictLimitUSD AS varchar(16)),
	[PLCY_EXCESS_USD] = CAST(ls.PolicyExcessUSD AS varchar(16)),
	[PLCY_EXPOSURE_USD] = CAST(ls.PolicyExposureUSD AS varchar(16)),
	[PLCY_DEDUCTIBLE_USD] = CAST(ls.PolicyDeductibleUSD AS varchar(16))
FROM [openbox].[Policy] pol
JOIN #PLCY_LIMIT ls
ON pol.lPolicySectionKey = ls.lPolicySectionKey
JOIN EDW_Staging.openbox.OriginalCurrency curr
ON ls.lSLLimitCcyKey = curr.lCurrencyKey

-- end main processing

-----------------------------------------------------------------------------------------------
--- START General Warranty expiry date UPDATEs moved here from SRC_LLOYDS_DB.SSIS.usp_LLYDS_Load_ATT_EDW as part of OB EDW2
-----------------------------------------------------------------------------------------------

--Update EDW_PREPROD.dbo.ATT_PLCY_EDW table with General Warranty expiry date for open box policies
		
TRUNCATE TABLE EDW_STAGING.dbo.MAP_OB_WI_DATES

INSERT INTO EDW_STAGING.[dbo].[MAP_OB_WI_DATES]
           ([PLCY_NBR]
           ,[lPolicySectionKey]
           ,[EXP_DATE_GEN_WARRANTIES])
SELECT DISTINCT
        LEFT([sSectionReference], 10) COLLATE Latin1_General_CI_AI AS PLCY_NBR ,
		lPolicySectionKey,
        [dtGeneralWarrantyExpiryDate] EXP_DATE_GEN_WARRANTIES
FROM    [SRC_LLOYDS_DB].[dbo].[PolicySection]
WHERE   [dtGeneralWarrantyExpiryDate] IS NOT NULL

-- update att plcy table  
UPDATE  attp
SET     EXP_DATE_GEN_WARRANTIES = wid.EXP_DATE_GEN_WARRANTIES
FROM    EDW_STAGING.[openbox].[Policy] attp
        INNER JOIN EDW_STAGING.dbo.MAP_OB_WI_DATES wid ON attp.lPolicySectionKey = wid.lPolicySectionKey

-- OB General Warranty Expiry Date for Onshore Construction policies

UPDATE  attp
SET     EXP_DATE_GEN_WARRANTIES = PS.dtProjectCompletionDate
--SELECT attp.PolicyReferenceID, attp.PolicyCode, PS.dtProjectCompletionDate
FROM    SRC_LLOYDS_DB..PolicyFolder F
		INNER JOIN SRC_LLOYDS_DB..Policy P ON F.lPolicyFolderKey = P.lPolicyFolderKey--
		INNER JOIN SRC_LLOYDS_DB..PolicyActivity PA ON P.lActivePolicyActivityKey = PA.lPolicyActivityKey
		INNER JOIN SRC_LLOYDS_DB..PolicySection PS ON PA.lPolicyActivityKey = PS.lPolicyActivityKey
														AND PA.lPrimarySectionKey = PS.lPolicySectionKey
		INNER JOIN SRC_LLOYDS_DB..EntityInstanceStates EIS ON EIS.lInstanceKey = P.lActivePolicyActivityKey
		INNER JOIN SRC_LLOYDS_DB..EntitystateMembers ESM ON ESM.lEntityStateMemberKey = EIS.lEntityStateMemberKey
		INNER JOIN SRC_LLOYDS_DB..Typeofreportinglayer TR ON PA.lTypeOfReportingLayerKey = TR.lTypeOfReportingLayerKey
		INNER JOIN EDW_STAGING.[openbox].[Policy] attp ON attp.PolicyReferenceID = P.sPolicyReference COLLATE Latin1_General_CI_AI
WHERE   1 = 1
		AND dtProjectCompletionDate IS NOT NULL
		AND EIS.lEntityKey = 611
		--AND attp.PolicyReferenceID = 'P07842S15A'
		AND attp.EXP_DATE_GEN_WARRANTIES IS NULL;

-----------------------------------------------------------------------------------------------
--- END General Warranty expiry date UPDATEs moved here from SRC_LLOYDS_DB.SSIS.usp_LLYDS_Load_ATT_EDW as part of OB EDW2
-----------------------------------------------------------------------------------------------

-----------------------------------------------------------------------------------------------
--- START sub product updates UPDATEs moved here from SRC_LLOYDS_DB.SSIS.usp_LLYDS_Load_ATT_EDW as part of OB EDW2
-----------------------------------------------------------------------------------------------

                UPDATE  att
                SET     POLICYSUBPRODUCT = lkp.POLICY_SUBPRODUCT--,
                FROM    edw_staging.openbox.Policy att
                        INNER JOIN edw_preprod.dbo.LOOKUP_SUBPRODUCT lkp
						ON lkp.LOB_CD = att.LineOfBusinessCode COLLATE DATABASE_DEFAULT
                WHERE   att.POLICYSUBPRODUCT IS NULL
                        AND lkp.LOB_CD NOT IN ( 'AV52', 'AVHL', 'AVLB' )
                        AND att.DEPT_CD NOT IN ( 'aval', 'avas', 'avga' )

                UPDATE  att
                SET     POLICYSUBPRODUCT = lkp.POLICY_SUBPRODUCT--,
                FROM    edw_staging.openbox.Policy att
                        INNER JOIN edw_preprod.dbo.LOOKUP_SUBPRODUCT lkp
						ON lkp.LOB_CD = att.LineOfBusinessCode COLLATE DATABASE_DEFAULT
                WHERE   att.POLICYSUBPRODUCT <> lkp.POLICY_SUBPRODUCT COLLATE DATABASE_DEFAULT
                        AND lkp.LOB_CD NOT IN ( 'AV52', 'AVHL', 'AVLB' )
                        AND att.DEPT_CD NOT IN ( 'aval', 'avas', 'avga' )

                UPDATE  att
                SET     POLICYSUBPRODUCT = 'Aviation'
                FROM    edw_staging.openbox.Policy att
                WHERE   att.LineOfBusinessCode IN ( 'AV52', 'AVHL', 'AVLB' )
                        AND att.DEPT_CD IN ( 'aval', 'avas', 'avga' )

                --DENG-149 We don't want NULLs in this field
                UPDATE  edw_staging.openbox.Policy
                SET     POLICYSUBPRODUCT = 'Other'
                WHERE   POLICYSUBPRODUCT IS NULL

-----------------------------------------------------------------------------------------------
--- START sub product updates UPDATEs moved here from SRC_LLOYDS_DB.SSIS.usp_LLYDS_Load_ATT_EDW as part of OB EDW2
-----------------------------------------------------------------------------------------------

-----------------------------------------------------------------------------------------------
--- START OB Program Indicator UPDATE moved here from SRC_LLOYDS_DB.SSIS.usp_LLYDS_Load_ATT_EDW as part of OB EDW2
-----------------------------------------------------------------------------------------------

-- OB Program Indicator
                UPDATE  attp
                SET     PGM_ProgramManager = LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(CASE
                                                              WHEN mm.policytype = 'Master'
                                                              THEN mm.ASSRD_LEGAL_NM
                                                              ELSE ISNULL(xx.ASSRD_LEGAL_NM,
                                                              mm.ASSRD_LEGAL_NM)
                                                              END, ' INC', ''),
                                                              ' lineslip', ''),
                                                              ' LIMITED', ''),
                                                              ' 2013', ''),
                                                              ' 2014', ''),
                                                              ' 2012', ''),
                                                              ' 2015', ''),
                                                              ' 2016', ''),
                                                              ' 2017', ''),
                                                              ' LTD', ''),
                                                              ' line-slip', ''),
                                                              ' pph', ''),
                                                              ' SRL', ''),
                                                              ' MASTER', ''),
                                                              ' UNDERWRITING',
                                                              ''), ' BINDER',
                                                              ''), ' LLOYD''S',
                                                              ''), ' USA', '')))
                FROM    ( SELECT DISTINCT
                                    mpd.PolicyReferenceID AS plcy_nbr,
                                    assrd.LegalName AS ASSRD_LEGAL_NM ,
                                    assrd.CompanyCode AS ASSRD_CD ,
                                    lkp.policytype ,
                                    lkp.masterpolicy
                          FROM      EDW_PREPROD.dbo.LOOKUP_binder lkp
                                    INNER JOIN edw_staging.openbox.Policy mpd ON mpd.PolicyReferenceID = lkp.policynumber COLLATE DATABASE_DEFAULT
                                                              AND lkp.source = 'openbox'
			                        INNER JOIN edw_staging.openbox.Company assrd ON mpd.Company_AssuredCode = assrd.CompanyCode
									AND assrd.AssuredFlag = 'Y'
                        ) mm
                        LEFT OUTER JOIN ( SELECT DISTINCT
                                                    mpd.PolicyReferenceID AS plcy_nbr ,
													assrd.LegalName AS ASSRD_LEGAL_NM ,
													assrd.CompanyCode AS ASSRD_CD ,
                                                    policytype ,
                                                    masterpolicy
                                          FROM      EDW_PREPROD.dbo.LOOKUP_binder lkp
													INNER JOIN edw_staging.openbox.Policy mpd ON mpd.PolicyReferenceID = lkp.policynumber COLLATE DATABASE_DEFAULT
																				AND lkp.source = 'openbox'
																				AND lkp.policytype like 'Master%'
													INNER JOIN edw_staging.openbox.Company assrd ON mpd.Company_AssuredCode = assrd.CompanyCode
													AND assrd.AssuredFlag = 'Y'                                                              
                                        ) xx ON xx.plcy_nbr = mm.masterpolicy COLLATE DATABASE_DEFAULT
                        INNER JOIN edw_staging.openbox.Policy attp ON mm.plcy_nbr = attp.PolicyReferenceID
                WHERE   attp.PGM_ProgramManager IS NULL

-----------------------------------------------------------------------------------------------
--- END OB Program Indicator UPDATE moved here from SRC_LLOYDS_DB.SSIS.usp_LLYDS_Load_ATT_EDW as part of OB EDW2
-----------------------------------------------------------------------------------------------

--If PolicyTypeCode is empty, set it to PLCY_PROD_GRP_NAME AKA PLCY_PROD_GRP
UPDATE edw_staging.openbox.Policy
SET PolicyTypeCode = ProductGroup_PolicyTypeCode
WHERE (PolicyTypeCode IS NULL OR LEN(TRIM(PolicyTypeCode)) = 0)

--We need to update PLCY_PROD_GRP_NAME AKA PLCY_PROD_GRP for aviation products (AFTER we set the PolicyTypeCode though...)
UPDATE edw_staging.openbox.Policy
SET ProductGroup_PolicyTypeCode = 'SPY'  -- note not an OB ProductGroup...
WHERE DEPT_CD IN ('avga', 'aval', 'avas', 'a1')


--Before setting ACTUARIAL_LOB, we need to set the branch correctly.

DROP TABLE IF EXISTS #stage_policy_llysing

SELECT  pol.sPolicyReference , --Declarations for P09720L
        br.branch_code
INTO #stage_policy_llysing
FROM    edw_staging.openbox.Policy a
        INNER JOIN SRC_LLOYDS_DB.dbo.Policy pol ON a.PolicyReferenceID = pol.sPolicyReference COLLATE Latin1_General_CI_AI
        INNER JOIN SRC_LLOYDS_DB.dbo.PolicyFolder pf ON pf.lPolicyFolderKey = pol.lPolicyFolderKey
        INNER JOIN SRC_LLOYDS_DB.dbo.TypeOfMasterPolicy tmpol ON tmpol.lTypeOfMasterPolicyKey = pf.lTypeOfMasterPolicyKey
        INNER JOIN ( SELECT
                        p.lPolicyKey ,
                        p.sPolicyReference
                        FROM
                        SRC_LLOYDS_DB.dbo.Policy p
                        WHERE
                        SUBSTRING(p.sPolicyReference,
                        1, 7) = 'P09720L'
                        AND CAST(SUBSTRING(p.sPolicyReference,
                        8, 2) AS INTEGER) >= 16
                    ) masterpol ON pol.lMasterPolicyKey = masterpol.lPolicyKey
        CROSS JOIN Insight.mapping.branches br
WHERE   pf.lTypeOfMasterPolicyKey <> 1 -- not open market
        AND br.branch_code = 'LLYSING'
UNION
SELECT  p.sPolicyReference , -- Masters for P09720L
        br.branch_code
FROM    SRC_LLOYDS_DB.dbo.Policy p
        CROSS JOIN Insight.mapping.branches br
WHERE   SUBSTRING(p.sPolicyReference,
                    1, 7) = 'P09720L'
        AND CAST(SUBSTRING(p.sPolicyReference,
                        8, 2) AS INTEGER) >= 16
        AND br.branch_code = 'LLYSING'

--SELECT * FROM #stage_policy_llysing

UPDATE pol
SET    BranchCode = llysing.branch_code
FROM edw_staging.openbox.Policy pol
JOIN #stage_policy_llysing llysing
ON pol.PolicyReferenceID = llysing.sPolicyReference

--ACTUARIAL_LOB
UPDATE pol
SET    ACTUARIAL_LOB = ISNULL(act_lob.actuarialLOB, 'Uncoded')
FROM edw_staging.openbox.Policy pol
--we need to join to Department to get the department name
LEFT OUTER JOIN edw_staging.openbox.Department dept
ON pol.DEPT_CD = dept.DEPT_CD
--we need to join to ProductGroup to get the section name
LEFT OUTER JOIN edw_staging.openbox.ProductGroup sect
ON pol.SectionCode = sect.SectionCode
LEFT OUTER JOIN edw_staging.dbo.stg_cbe_policy_act_lob act_lob
ON pol.BranchCode = act_lob.BranchCode
AND pol.Company_InsuredCode = act_lob.InsurerCode
--we need to get the name... We only have 3 possibilities - PRO, CAS, SPY - SPY is not an OB product group
AND CASE WHEN pol.ProductGroup_PolicyTypeCode = 'SPY' THEN 'SPECIALTY'
     WHEN pol.ProductGroup_PolicyTypeCode = 'CAS' THEN 'CASUALTY'
     WHEN pol.ProductGroup_PolicyTypeCode = 'PRO' THEN 'PROPERTY' END = act_lob.ProductGroupName
AND dept.DEPT_NAME = act_lob.ProductDepartmentName
AND sect.SectionName = act_lob.SectionName
 --we need to get the name... We only have 2 possibilities - CM, OCC
AND CASE WHEN pol.PolicyCoverageTypeCode = 'CM' THEN 'Claims Made'
     WHEN pol.PolicyCoverageTypeCode = 'OCC' THEN 'Occurrence' END = act_lob.PolicyCoverageType
			
			
--Code Begin SD-249673 Set Maintenance Period 
--Note nMaintenancePeriod is at the section level, so can change depending on the active section.
--Ideally this field should be stored at the section level in EDW.
--UPDATE pol
--SET pol.MaintenancePeriod = ps.nMaintenancePeriod
--FROM    [SRC_LLOYDS_DB].[dbo].[PolicySection] ps
--	INNER JOIN edw_staging.openbox.Policy pol ON attp.PLCY_NBR = LEFT(ps.[sSectionReference], 10) COLLATE Latin1_General_CI_AI

UPDATE  attp
SET     attp.MaintenancePeriod = ps.nMaintenancePeriod
--SELECT attp.PolicyReferenceID, attp.PolicyCode, PS.dtProjectCompletionDate
FROM    SRC_LLOYDS_DB..PolicyFolder F
		INNER JOIN SRC_LLOYDS_DB..Policy P ON F.lPolicyFolderKey = P.lPolicyFolderKey--
		INNER JOIN SRC_LLOYDS_DB..PolicyActivity PA ON P.lActivePolicyActivityKey = PA.lPolicyActivityKey
		INNER JOIN SRC_LLOYDS_DB..PolicySection PS ON PA.lPolicyActivityKey = PS.lPolicyActivityKey
														AND PA.lPrimarySectionKey = PS.lPolicySectionKey
		INNER JOIN EDW_STAGING.[openbox].[Policy] attp ON attp.PolicyReferenceID = P.sPolicyReference COLLATE Latin1_General_CI_AI

--code end  SD-249673 Set Maintanance period code end 

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[Policy];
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

