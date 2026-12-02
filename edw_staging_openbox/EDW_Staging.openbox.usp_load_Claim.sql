-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_Claim


CREATE PROCEDURE [openbox].[usp_load_Claim]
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
TRUNCATE TABLE [openbox].[Claim]

SELECT DISTINCT
	'LCL' + CONVERT(VARCHAR(200),CL.lClaimKey) AS CLM_CD,
	CONVERT(VARCHAR(200),COALESCE(CL.sClaimDescription, 'Uncoded')) AS CLM_NAME,
	CONVERT(VARCHAR(200),CL.sClaimReference) AS CLM_MST_REF,
	CONVERT(VARCHAR(200),SD.SectionDetailCode) AS MSTR_PLCY_CD,
	'1' AS CLM_TYPE_CD,
	CASE WHEN sEntityStateMember = 'Closed' THEN '4' ELSE 'LR' + CONVERT(VARCHAR(25),ESM.lEntitystatememberKey) END AS CLM_STAT_CD,
	CONVERT(VARCHAR(200),COALESCE(C.BrokerContactCode, 'Uncoded')) AS LOSS_BRKR_REF1,
	CONVERT(VARCHAR(200),COALESCE(C.BrokerCompanyCode, 'Uncoded')) AS LOSS_BRKR_REF2,
	CASE
		WHEN ISNULL(CL.dtLossFrom,0) = 0 AND ISNULL(CL.dtClaimMadeFrom,0) = 0 THEN CONVERT(VARCHAR(10),CL.dtClaim1stReported,101) 
		WHEN ISNULL(CL.dtLossFrom,0) = 0 THEN CONVERT(VARCHAR(10),CL.dtClaimMadeFrom,101) 
		ELSE CONVERT(VARCHAR(10),CL.dtLossFrom,101) 
	END AS DT_LOSS_FROM,
	CONVERT(VARCHAR,COALESCE(CL.dtLossTo, '01/01/1900'),101) AS DT_LOSS_TO,
	'01/01/1900' AS EVNT_DT,
	CONVERT(VARCHAR,COALESCE(CL.dtClaim1stReported, '01/01/1900'),101) AS ADVSD_DT,
	CONVERT(VARCHAR,COALESCE(CL.dtClaim1stReported, '01/01/1900'),101) AS ATTACH_DT,
	CONVERT(VARCHAR,COALESCE(CAST(CM.DT_LAST_MVMT AS DATETIME), '01/01/1900'),101) AS DT_LAST_MVMT,
	CONVERT(VARCHAR,COALESCE(LUPD.LastUpdatedDate, '01/01/1900'),101) AS DT_LAST_SEEN,
	CONVERT(VARCHAR,COALESCE(CL.dtReviewed, '01/01/1900'),101) AS NEXT_REV_DT,
	CONVERT(VARCHAR,COALESCE(LUPD.LastUpdatedDate, '01/01/1900'),101) AS DT_LAST_UPDT,
	CONVERT(VARCHAR,COALESCE(CL.dtClosed, '01/01/1900'),101) AS CLM_CLSD_DT,
	'-9999' AS DT_LOSS_QUAL_CD,
	COALESCE(Cat.CAT_CD, '-9999') AS LVL1_CAT_CD,
	'-9999' AS LVL2_CAT_CD,
	'-9999' AS LVL3_CAT_CD,
	'LLY' AS HNDL_BRANCH_CD,
	'-9999' AS ORGN_BRANCH_CD,
	'-9999' AS SBRGTN_CD,
	'-9999' AS DNL_REASON_CD,
	CASE 
		WHEN CA.ACTN_CD IS NULL 
		THEN 
			CASE
				WHEN fineos.[Action] IS NULL THEN
					'-9999'
				WHEN fineos.[Action] IS NOT NULL THEN
					CASE
						WHEN fineos.[Action] = 'B - Not Reached Limit' THEN
							'CSB'
						WHEN fineos.[Action] = 'C - Unlikely Exposure' THEN
							'CSC'
						WHEN fineos.[Action] = 'D - Potential Exposure' THEN
							'CSD'
						WHEN fineos.[Action] = 'R - Case Reserved' THEN
							'CSR'
						ELSE
							'-9999'
					END
			END
		ELSE CA.ACTN_CD
	END AS ACTN_CD,
	'-9999' AS CLM_HNDLR_CD,
	COALESCE(fineos.[Claim Handler], 'Uncoded') AS CLM_HNDLR_NAME,
	COALESCE(P.Employee_UnderwriterCode, '-9999') AS EMP_CLM_HNDLR_CD,
	'-9999' AS INTGRTD_OCC_CD,
	'-9999' AS NRTV_GRP_CD,
	P.Company_AssuredCode AS CLMT_CD,
	P.Company_BrokerCode AS LOSS_BRKR_CD,
	P.Company_AssuredCode AS ASSRD_CD,
	'-9999' AS USR_LAST_UPDT_CD,
	COALESCE(CLA.LOSS_AREA_CD, '-9999') AS LOSS_AREA_CD,
	COALESCE(CL.sLocationDescription, 'Uncoded') AS LOSS_AREA_NAME,
	COALESCE(LC.LOSS_ANLYS_CD, '-9999') AS LOSS_CAUSE_CD,
	'-9999' AS LOSS_ANLYS2_CD,
	'-9999' AS LOSS_ANLYS3_CD,
	'-9999' AS LOSS_ANLYS4_CD,
	'Uncoded' AS ADVICE_TYPE_QUALIFIER,
	NULL AS DIARY_DUE_DT,
	NULL AS DIARY_FREQ,
	NULL AS DIARY_EMPLOYEE_NM,
	1 AS source_key,
	NULL AS CLAIMANT_REOPENED_DATE,
	CL.lClaimKey AS lClaimKey,
	CL.lPolicySectionKey AS lPolicySectionKey
	INTO #opbTemp
FROM 
	SRC_LLOYDS_DB.dbo.Claim CL INNER JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON CL.lPolicySectionKey=PS.lPolicySectionKey
	JOIN EDW_Staging.openbox.SectionDetail SD ON PS.lOriginalPolicySectionKey = SD.lOriginalPolicySectionKey --transaction has to be joined with loriginal
	JOIN EDW_Staging.openbox.Policy P ON P.lPolicyKey = SD.lPolicyKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.EntityInstanceStates EIS ON EIS.lInstanceKey = CL.lClaimKey 
	INNER JOIN SRC_LLOYDS_DB.dbo.EntitystateMembers ESM ON ESM.lEntitystatememberKey = EIS.LentitySTateMemberkey
	---LKPS
	LEFT JOIN EDW_Staging.openbox.BrokerContact C ON C.lContactLiaisonKey = CL.lBrokerKey
	LEFT JOIN
	(
	SELECT
		lClaimKey,
		MAX(CONVERT(varchar(50),dtMovementDate)) AS DT_LAST_MVMT
	FROM SRC_LLOYDS_DB.dbo.ClaimMovement CM
	GROUP BY  lClaimKey
	) CM ON CM.lClaimKey = CL.lClaimKey
	LEFT JOIN  
	(
		SELECT 
			b.dtDateAmended AS LastUpdatedDate,
			ISNULL(c.sFullName, sname) AS sSecurityUserName,
			CL.lClaimKey,
			ROW_NUMBER() OVER (PARTITION BY CL.lClaimKey ORDER BY b.dtDateAmended DESC) AS RowNum		   
		FROM SRC_LLOYDS_DB.dbo.AuditRows a
			INNER JOIN SRC_LLOYDS_DB.dbo.AuditHeader b ON a.lAuditHeaderKey = b.lAuditHeaderKey
			LEFT JOIN SRC_LLOYDS_DB.dbo.vSecurityUsers c ON c.lSecurityUserKey = b.lSecurityUserKey
			INNER JOIN SRC_LLOYDS_DB.dbo.Claim CL on CL.lClaimKey = a.lAuditObjectInstanceKey
		WHERE 
			a.lAuditObjectKey = (select lentitykey from SRC_LLOYDS_DB.dbo.entity where stable = 'Claim') --614
			AND b.nAuditObject = 1 -- LEAVE HARDCODED TO 1 WHICH IS TABLE, WE ALSO AUDIT METADATA CHANGE WHICH YOU WILL NOT BE CONCERNED WITH
	) LUPD ON LUPD.lClaimKey = CL.lClaimKey
	LEFT JOIN EDW_Staging.openbox.ClaimCatastrophe CAT ON CL.lCatCodeKey=Cat.lCatCodeKey
	LEFT JOIN EDW_Staging.openbox.ClaimLossArea CLA ON CLA.LOSS_AREA_NAME = CL.sLocationDescription
	LEFT JOIN EDW_Staging.openbox.ClaimLossCause LC ON CL.lTypeOfLossKey=LC.lTypeOfLossKey
	LEFT JOIN EDW_Staging.openbox.ClaimAction CA on CL.lTypeOfServerityCodeKey = CA.lTypeOfServerityCodeKey
    LEFT JOIN
        (
            SELECT tcd.UCR 'UCR',
                toff.Name 'Action',
                tusr.Name AS [Claim Handler]
            FROM AW_SRC.fineos.TOCCase tc
                JOIN AW_SRC.fineos.TOCProcessInstance tpi
                    ON tpi.I_OCCASE_ResultingFrom = tc.I
                    AND tpi.C_OCCASE_ResultingFrom = tc.C
                JOIN AW_SRC.fineos.VOSUser tusr
                    ON tpi.I_OSUSER_PWF = tusr.i
                    AND tpi.C_OSUSER_PWF = tusr.c
                JOIN AW_SRC.fineos.TOLClaim tclm
                    ON tclm.I_OCCASE_ClaimCase = tc.I
                    AND tclm.C_OCCASE_ClaimCase = tc.C
                JOIN  --use the most recent TCD entry
        (
        SELECT UCR, LASTUPDATEDATE, OfficeID, I_CLM_Claim, C_CLM_Claim
        , RANK() OVER (PARTITION BY UCR ORDER BY LASTUPDATEDATE DESC) AS LastUpdateRank
        FROM aw_src.fineos.TLondonMktsClaimDetails
        ) tcd
                    ON tcd.I_CLM_Claim = tclm.I
                    AND tcd.C_CLM_Claim = tclm.C
                    AND tcd.LastUpdateRank = 1
                JOIN AW_SRC.fineos.TlondonMktsCaseExtension tce
                    ON tce.I_OCCASE_TheCase = tc.I
                    AND tce.C_OCCASE_TheCase = tc.C
                JOIN AW_SRC.fineos.TODomainInstance toff
                    ON toff.I = tcd.OfficeID
                    AND toff.I_ODOM_Insts = 2449
            WHERE 1 = 1
        --AND tcd.ucr = 'B0702AD005260KAB'
        --AND tcd.ucr = 'B0509PL1600037ARF'
        --AND tcd.ucr = 'B11030011342016'
                AND toff.Name != 'Unknown'
        ) fineos
        ON CL.sUCR = fineos.UCR

WHERE EIS.lEntityKey = 445 AND (LUPD.RowNum=1 OR LUPD.RowNum IS NULL)

INSERT INTO [openbox].[Claim]
SELECT * FROM #opbTemp

DROP TABLE IF EXISTS #opbTemp


-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[Claim];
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
