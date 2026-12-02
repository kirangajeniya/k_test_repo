-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_tds_ri_claims


CREATE PROCEDURE openbox.usp_load_tds_ri_claims
AS

/*****************************************************************************
 **   Name:  EDW_STAGING.openbox.usp_load_tds_ri_claims
 **   Desc:     updates table
 **   Tables:   EDW_Staging.openbox.tds_ri_claims
 **               
 **
 **   Date:			Author:             Description:
 **   ----------    ------------        ---------------------------------------
 **	  01Nov2021		Robert Mc Gonigle	Created from [SSIS].[usp_LLYDS_TIRS_TDS_Claim_LLYDS] for EDW2.
 ******************************************************************************/

    SET NOCOUNT ON;
    SET ANSI_WARNINGS OFF; 
                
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
        @vs_object_name VARCHAR(50);

    SET @vn_error = 0;
    SET @vs_process_name = OBJECT_SCHEMA_NAME(@@PROCID) + '.'
        + OBJECT_NAME(@@PROCID);
    SET @vn_rows_processed = 0;
    SET @vdt_process_start_datetime = CURRENT_TIMESTAMP;

    IF NOT EXISTS ( SELECT  etl_controller_key
                    FROM    ETL.dbo.etl_controller
                    WHERE   process_name = @vs_process_name )
        BEGIN
              
            SET @vs_user_message = 'Error: Initial logging failed '
                + @vs_process_name + '.  Process was halted.';
                            
            /*Log error in error_log table */

            EXEC ETL.dbo.insert_error_log @process_name = @vs_process_name,
                @object_name = @vs_object_name,
                @user_message = @vs_user_message, @status = 0,
                @remedy = 'Contact EDW team';

            /*Raise error to SQL Agent*/
        
            
            SET @vn_error_severity = 1;
            SET @vn_error_state = 10;
            RAISERROR ( @vs_user_message, @vn_error_severity, @vn_error_state );
        END;

    ELSE
        BEGIN


            BEGIN TRY 

                BEGIN TRANSACTION; 


                TRUNCATE TABLE EDW_Staging.openbox.tds_ri_claims;

-- Indemnity
                INSERT  INTO EDW_Staging.openbox.tds_ri_claims
                        ( CLM_TXN_CD ,
                          TXN_CURR_CD ,
                          STLMT_CURR_CD ,
                          CLM_CURR_CD ,
                          CNTRCT_SEC_NBR ,
                          REGT_DT ,
                          PYMNT_REQ_DT ,
                          LAST_MOD_TCH_DT ,
                          SUN_EXPRT_DT ,
                          ACCNT_YR ,
                          ENTR_DT ,
                          LOSS_DT ,
                          RPRT_DT ,
                          DSP_DT ,
                          CDNT_CLSD_DT ,
                          PLCY_PRD_FRM ,
                          PLCY_PRD_TO ,
                          LAST_MOD_DT ,
                          IDMNT_AMT ,
                          EXPNS_AMT ,
                          CHNG_RESRV ,
                          CHNG_AC_RESRV ,
                          CHNG_LAE ,
                          AWAC_EXPNS ,
                          REC_AMT ,
                          RINST_PREM ,
                          BRKRG ,
                          TAX ,
                          IDMNT_FGU ,
                          EXP_FGU ,
                          CHNG_RES_FGU ,
                          STLMT_AMT ,
                          CHG_TOT_INCURRED ,
                          TOT_PAID ,
                          CLM_CD ,
                          BANK_ACCT_DESC
                        , source_key	
                        )
                        SELECT  'LCLM'
                                + CONVERT(VARCHAR(200), CM.lClaimMovementKey) AS CLM_TXN_CD ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), cu1.SCCY),
                                                     '')) = 0 THEN '-9999'
                                     ELSE CONVERT(VARCHAR(200), cu1.SCCY)
                                END AS TXN_CURR_CD ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), cu2.SCCY),
                                                     '')) = 0 THEN '-9999'
                                     ELSE CONVERT(VARCHAR(200), cu2.SCCY)
                                END AS STLMT_CURR_CD ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), cu3.SCCY),
                                                     '')) = 0 THEN '-9999'
                                     ELSE CONVERT(VARCHAR(200), cu3.SCCY)
                                END AS CLM_CURR_CD ,
								
							   CNTRCT_SEC_NBR = CASE WHEN p.nYearOfAccount >= 2016
                                   THEN PF.sFolderReference
                                        + RIGHT(P.sPolicyReference, 1)
                                        + CONVERT(VARCHAR, p.nYearOfAccount) + CONVERT(VARCHAR, PS.lOriginalPolicySectionKey)
                                   WHEN P.lPolicyKey IN ( 8956,9321,9322, 9410)
                                   THEN PF.sFolderReference
                                        + RIGHT(P.sPolicyReference, 1)
                                        + CONVERT(VARCHAR, p.nYearOfAccount) + CONVERT(VARCHAR, PS.lOriginalPolicySectionKey)
                                   ELSE PF.sFolderReference
                                        + CONVERT(VARCHAR, p.nYearOfAccount) + CONVERT(VARCHAR, PS.lOriginalPolicySectionKey)
                              END ,
							   

                                --PF.sFolderReference
                                --+ CONVERT(VARCHAR, p.nYearOfAccount)
                                --+ CONVERT(VARCHAR, CASE PS.lOriginalPolicySectionKey
                                --                     WHEN 14514 THEN 13991
                                --                     ELSE PS.lOriginalPolicySectionKey
                                --                   END) AS CNTRCT_SEC_NBR ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), CM.dtMovementDate, 101),
                                                     '')) = 0
                                     THEN '01/01/1900'
                                     ELSE CONVERT(VARCHAR(200), CM.dtMovementDate, 101)
                                END AS REGT_DT ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), CM.dtPeriod, 101),
                                                     '')) = 0
                                     THEN '01/01/1900'
                                     ELSE CONVERT(VARCHAR(200), CM.dtPeriod, 101)
                                END AS PYMNT_REQ_DT ,
                                COALESCE(CONVERT(VARCHAR(10), LUPD.LastUpdatedDate, 101),
                                         '01/01/1900') AS LAST_MOD_TCH_DT ,
                                '01/01/1900' AS SUN_EXPRT_DT ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), ap.nYear),
                                                     '')) = 0 THEN '1900'
                                     ELSE CONVERT(VARCHAR(200), ap.nYear)
                                END AS ACCNT_YR ,
                                COALESCE(CONVERT(VARCHAR(10), LUPA.EntryDate, 101),
                                         '01/01/1900') AS ENTR_DT ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), COALESCE(CL.dtLossFrom,
                                                              CL.dtClaimMadeFrom), 101),
                                                     '')) = 0
                                     THEN '01/01/1900'
                                     ELSE CONVERT(VARCHAR(200), COALESCE(CL.dtLossFrom,
                                                              CL.dtClaimMadeFrom), 101)
                                END AS LOSS_DT ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), CM.dtsystemmovementdate, 101),
                                                     '')) = 0
                                     THEN '01/01/1900'
                                     ELSE CONVERT(VARCHAR(200), CM.dtsystemmovementdate, 101)
                                END AS RPRT_DT ,
                                '01/01/1900' AS DSP_DT ,
                                '01/01/1900' AS CDNT_CLSD_DT ,
                                CONVERT(VARCHAR(10), ISNULL(p.dtPeriodFrom,
                                                            '01/01/1900'), 101) AS PLCY_PRD_FRM ,
                                CONVERT(VARCHAR(10), ISNULL(p.dtPeriodTo,
                                                            '01/01/1900'), 101) AS PLCY_PRD_TO ,
                                COALESCE(CONVERT(VARCHAR(10), LUPD.LastUpdatedDate, 101),
                                         '01/01/1900') AS LAST_MOD_DT ,
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), CM.dPaidThisTimeOrigShare),
                                                ''), '0.00') AS IDMNT_AMT ,  -- only for payment
                                '0.00' AS EXPNS_AMT , -- only for payment
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), CM.dTotalReserveMovementOrigShare),
                                                ''), '0.00') AS CHNG_RESRV ,
                                '0.00' AS CHNG_AC_RESRV ,
                                '0.00' AS CHNG_LAE ,
                                '0.00' AS AWAC_EXPNS ,
                                '0.00' AS REC_AMT ,
                                '0.00' AS RINST_PREM ,
                                '0.00' AS BRKRG ,
                                '0.00' AS TAX ,
                                '0.00' AS IDMNT_FGU ,
                                '0.00' AS EXP_FGU ,
                                '0.00' AS CHNG_RES_FGU ,
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), CM.dPaidThisTimeSettShare),
                                                ''), '0.00') AS STLMT_AMT ,
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), ( CM.dTotalReserveMovementOrigShare )
                                                + ( CM.dPaidThisTimeOrigShare )),
                                                ''), '0.00') AS CHG_TOT_INCURRED ,
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), CM.dPaidThisTimeOrigShare),
                                                ''), '0.00') AS TOT_PAID ,
                                'LCL'
                                + CONVERT(VARCHAR(200), CS.lClaimSectionKey) AS CLM_CD ,
                                ISNULL(lba.BankAccountDesc, 'Uncoded') AS BANK_ACCT_DESC
                                ,1 AS source_key
                        FROM    SRC_LLOYDS_DB.dbo.ClaimMovement CM
                                INNER JOIN SRC_LLOYDS_DB.dbo.ClaimSection CS ON CS.lClaimSectionKey = CM.lClaimSectionKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.Claim CL ON CS.lClaimKey = CL.lClaimKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.Policy p ON CL.lPolicyKey = p.lPolicyKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.PolicyFolder PF ON PF.lPolicyFolderKey = p.lPolicyFolderKey
                                JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON CS.lPolicySectionKey = PS.lPolicySectionKey
                                LEFT JOIN SRC_LLOYDS_DB.dbo.accountperiod ap ON ap.lAccountPeriodKey = CM.lAccountPeriodKey
                                LEFT OUTER JOIN SRC_LLOYDS_DB.dbo.Currency cu1 ON cu1.LCURRENCYKEY = CM.lPaidCcyOrigKey
                                LEFT OUTER JOIN SRC_LLOYDS_DB.dbo.Currency cu2 ON cu2.LCURRENCYKEY = CM.lSettCcyKey
                                LEFT OUTER JOIN SRC_LLOYDS_DB.dbo.Currency cu3 ON cu3.LCURRENCYKEY = CM.lReserveCcyOrigKey
                                LEFT OUTER JOIN -- 
                                ( SELECT    b.dtDateAmended AS LastUpdatedDate ,
                                            CL.lClaimKey ,
                                            ROW_NUMBER() OVER ( PARTITION BY CL.lClaimKey ORDER BY b.dtDateAmended DESC ) AS RowNumD
                                  FROM      SRC_LLOYDS_DB.dbo.AuditRows a
                                            INNER JOIN SRC_LLOYDS_DB.dbo.AuditHeader b ON a.lAuditHeaderKey = b.lAuditHeaderKey
                                            LEFT JOIN SRC_LLOYDS_DB.dbo.vSecurityUsers c ON c.lSecurityUserKey = b.lSecurityUserKey
                                            INNER JOIN SRC_LLOYDS_DB.dbo.Claim CL ON CL.lClaimKey = a.lAuditObjectInstanceKey
                                  WHERE     1 = 1
                                            AND a.lAuditObjectKey = ( SELECT
                                                              lEntityKey
                                                              FROM
                                                              SRC_LLOYDS_DB.dbo.Entity
                                                              WHERE
                                                              sTable = 'Claim'
                                                              ) --614
                                            AND b.nAuditObject = 1 -- LEAVE HARDCODED TO 1 WHICH IS TABLE, WE ALSO AUDIT METADATA CHANGE WHICH YOU WILL NOT BE CONCERNED WITH
                                ) LUPD ON LUPD.lClaimKey = CL.lClaimKey
                                          AND RowNumD = 1
                                LEFT OUTER JOIN -- 
                                ( SELECT    b.dtDateAmended AS EntryDate ,
                                            CL.lClaimKey ,
                                            ROW_NUMBER() OVER ( PARTITION BY CL.lClaimKey ORDER BY b.dtDateAmended ASC ) AS RowNumA
                                  FROM      SRC_LLOYDS_DB.dbo.AuditRows a
                                            INNER JOIN SRC_LLOYDS_DB.dbo.AuditHeader b ON a.lAuditHeaderKey = b.lAuditHeaderKey
                                            LEFT JOIN SRC_LLOYDS_DB.dbo.vSecurityUsers c ON c.lSecurityUserKey = b.lSecurityUserKey
                                            INNER JOIN SRC_LLOYDS_DB.dbo.Claim CL ON CL.lClaimKey = a.lAuditObjectInstanceKey
                                  WHERE     1 = 1
                                            AND a.lAuditObjectKey = ( SELECT
                                                              lEntityKey
                                                              FROM
                                                              SRC_LLOYDS_DB.dbo.Entity
                                                              WHERE
                                                              sTable = 'Claim'
                                                              ) --614
                                            AND b.nAuditObject = 1 -- LEAVE HARDCODED TO 1 WHICH IS TABLE, WE ALSO AUDIT METADATA CHANGE WHICH YOU WILL NOT BE CONCERNED WITH
                                ) LUPA ON LUPA.lClaimKey = CL.lClaimKey
                                          AND RowNumA = 1
                                LEFT JOIN SRC_LLOYDS_DB.lkp.LOOKUP_BANK_ACCOUNT lba ON ( PS.lTypeOfTrustFundKey = lba.lTypeOfTrustFundKey
                                                              AND CM.lSettCcyKey = lba.lSettlementCurrencyKey
                                                              )
                                INNER JOIN SRC_LLOYDS_DB.dbo.Typeofreportinglayer rl ON PS.lTypeOfReportingLayerKey = rl.lTypeOfReportingLayerKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.TypeOfProductgroup pg ON pg.lTypeOfProductGroupKey = rl.lTypeOfProductGroupKey
                        WHERE   CM.lTransactionTypeKey = 15 --indemnity
                                AND pg.sCode = 'RI';


-- Fee

                INSERT  INTO EDW_Staging.openbox.tds_ri_claims
                        ( CLM_TXN_CD ,
                          TXN_CURR_CD ,
                          STLMT_CURR_CD ,
                          CLM_CURR_CD ,
                          CNTRCT_SEC_NBR ,
                          REGT_DT ,
                          PYMNT_REQ_DT ,
                          LAST_MOD_TCH_DT ,
                          SUN_EXPRT_DT ,
                          ACCNT_YR ,
                          ENTR_DT ,
                          LOSS_DT ,
                          RPRT_DT ,
                          DSP_DT ,
                          CDNT_CLSD_DT ,
                          PLCY_PRD_FRM ,
                          PLCY_PRD_TO ,
                          LAST_MOD_DT ,
                          IDMNT_AMT ,
                          EXPNS_AMT ,
                          CHNG_RESRV ,
                          CHNG_AC_RESRV ,
                          CHNG_LAE ,
                          AWAC_EXPNS ,
                          REC_AMT ,
                          RINST_PREM ,
                          BRKRG ,
                          TAX ,
                          IDMNT_FGU ,
                          EXP_FGU ,
                          CHNG_RES_FGU ,
                          STLMT_AMT ,
                          CHG_TOT_INCURRED ,
                          TOT_PAID ,
                          CLM_CD ,
                          BANK_ACCT_DESC
                         ,source_key
                        )
                        SELECT  'LCLM'
                                + CONVERT(VARCHAR(200), CM.lClaimMovementKey) AS CLM_TXN_CD ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), cu1.SCCY),
                                                     '')) = 0 THEN '-9999'
                                     ELSE CONVERT(VARCHAR(200), cu1.SCCY)
                                END AS TXN_CURR_CD ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), cu2.SCCY),
                                                     '')) = 0 THEN '-9999'
                                     ELSE CONVERT(VARCHAR(200), cu2.SCCY)
                                END AS STLMT_CURR_CD ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), cu3.SCCY),
                                                     '')) = 0 THEN '-9999'
                                     ELSE CONVERT(VARCHAR(200), cu3.SCCY)
                                END AS CLM_CURR_CD ,
                                PF.sFolderReference
                                + CONVERT(VARCHAR, p.nYearOfAccount)
                                + CONVERT(VARCHAR, PS.lOriginalPolicySectionKey) AS CNTRCT_SEC_NBR ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), CM.dtMovementDate, 101),
                                                     '')) = 0
                                     THEN '01/01/1900'
                                     ELSE CONVERT(VARCHAR(200), CM.dtMovementDate, 101)
                                END AS REGT_DT ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), CM.dtPeriod, 101),
                                                     '')) = 0
                                     THEN '01/01/1900'
                                     ELSE CONVERT(VARCHAR(200), CM.dtPeriod, 101)
                                END AS PYMNT_REQ_DT ,
                                COALESCE(CONVERT(VARCHAR(10), LUPD.LastUpdatedDate, 101),
                                         '01/01/1900') AS LAST_MOD_TCH_DT ,
                                '01/01/1900' AS SUN_EXPRT_DT ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), ap.nYear),
                                                     '')) = 0 THEN '-9999'
                                     ELSE CONVERT(VARCHAR(200), ap.nYear)
                                END AS ACCNT_YR ,
                                COALESCE(CONVERT(VARCHAR(10), LUPA.EntryDate, 101),
                                         '01/01/1900') AS ENTR_DT ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), COALESCE(CL.dtLossFrom,
                                                              CL.dtClaimMadeFrom), 101),
                                                     '')) = 0
                                     THEN '01/01/1900'
                                     ELSE CONVERT(VARCHAR(200), COALESCE(CL.dtLossFrom,
                                                              CL.dtClaimMadeFrom), 101)
                                END AS LOSS_DT ,
                                CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), CM.dtsystemmovementdate, 101),
                                                     '')) = 0
                                     THEN '01/01/1900'
                                     ELSE CONVERT(VARCHAR(200), CM.dtsystemmovementdate, 101)
                                END AS RPRT_DT ,
                                '01/01/1900' AS DSP_DT ,
                                '01/01/1900' AS CDNT_CLSD_DT ,
                                CONVERT(VARCHAR(10), ISNULL(p.dtPeriodFrom,
                                                            '01/01/1900'), 101) AS PLCY_PRD_FRM ,
                                CONVERT(VARCHAR(10), ISNULL(p.dtPeriodTo,
                                                            '01/01/1900'), 101) AS PLCY_PRD_TO ,
                                COALESCE(CONVERT(VARCHAR(10), LUPD.LastUpdatedDate, 101),
                                         '01/01/1900') AS LAST_MOD_DT ,
                                '0.00' AS IDMNT_AMT ,  -- only for fee
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), CM.dPaidThisTimeOrigShare),
                                                ''), '0.00') AS EXPNS_AMT , -- only for fee
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), CM.dTotalReserveMovementOrigShare),
                                                ''), '0.00') AS CHNG_RESRV ,
                                '0.00' AS CHNG_AC_RESRV ,
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), CM.dPaidThisTimeOrigShare),
                                                ''), '0.00') AS CHNG_LAE ,
                                '0.00' AS AWAC_EXPNS ,
                                '0.00' AS REC_AMT ,
                                '0.00' AS RINST_PREM ,
                                '0.00' AS BRKRG ,
                                '0.00' AS TAX ,
                                '0.00' AS IDMNT_FGU ,
                                '0.00' AS EXP_FGU ,
                                '0.00' AS CHNG_RES_FGU ,
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), CM.dPaidToDateSettShare),
                                                ''), '0.00') AS STLMT_AMT ,
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), ( CM.dTotalReserveOrigShare )
                                                + ( CM.dPaidToDateOrigShare )),
                                                ''), '0.00') AS CHG_TOT_INCURRED ,
                                COALESCE(NULLIF(CONVERT(VARCHAR(200), CM.dPaidToDateOrigShare),
                                                ''), '0.00') AS TOT_PAID ,
                                'LCL'
                                + CONVERT(VARCHAR(200), CS.lClaimSectionKey) AS CLM_CD ,
                                ISNULL(lba.BankAccountDesc, 'Uncoded') AS BANK_ACCT_DESC
                               ,1 AS source_key
                        FROM    SRC_LLOYDS_DB.dbo.ClaimMovement CM
                                INNER JOIN SRC_LLOYDS_DB.dbo.ClaimSection CS ON CS.lClaimSectionKey = CM.lClaimSectionKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.Claim CL ON CS.lClaimKey = CL.lClaimKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.Policy p ON CL.lPolicyKey = p.lPolicyKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.PolicyFolder PF ON PF.lPolicyFolderKey = p.lPolicyFolderKey
                                JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON CS.lPolicySectionKey = PS.lPolicySectionKey
                                LEFT JOIN SRC_LLOYDS_DB.dbo.accountperiod ap ON ap.lAccountPeriodKey = CM.lAccountPeriodKey
                                LEFT OUTER JOIN SRC_LLOYDS_DB.dbo.Currency cu1 ON cu1.LCURRENCYKEY = CM.lPaidCcyOrigKey
                                LEFT OUTER JOIN SRC_LLOYDS_DB.dbo.Currency cu2 ON cu2.LCURRENCYKEY = CM.lSettCcyKey
                                LEFT OUTER JOIN SRC_LLOYDS_DB.dbo.Currency cu3 ON cu3.LCURRENCYKEY = CM.lReserveCcyOrigKey
                                LEFT OUTER JOIN -- using audit tables to get latest touch for certain claim
                                ( SELECT    b.dtDateAmended AS LastUpdatedDate ,
                                            CL.lClaimKey ,
                                            ROW_NUMBER() OVER ( PARTITION BY CL.lClaimKey ORDER BY b.dtDateAmended DESC ) AS RowNumD
                                  FROM      SRC_LLOYDS_DB.dbo.AuditRows a
                                            INNER JOIN SRC_LLOYDS_DB.dbo.AuditHeader b ON a.lAuditHeaderKey = b.lAuditHeaderKey
                                            LEFT JOIN SRC_LLOYDS_DB.dbo.vSecurityUsers c ON c.lSecurityUserKey = b.lSecurityUserKey
                                            INNER JOIN SRC_LLOYDS_DB.dbo.Claim CL ON CL.lClaimKey = a.lAuditObjectInstanceKey
                                  WHERE     1 = 1
                                            AND a.lAuditObjectKey = ( SELECT
                                                              lEntityKey
                                                              FROM
                                                              SRC_LLOYDS_DB.dbo.Entity
                                                              WHERE
                                                              sTable = 'Claim'
                                                              ) --614
                                            AND b.nAuditObject = 1 -- LEAVE HARDCODED TO 1 WHICH IS TABLE, WE ALSO AUDIT METADATA CHANGE WHICH YOU WILL NOT BE CONCERNED WITH
                                ) LUPD ON LUPD.lClaimKey = CL.lClaimKey
                                          AND RowNumD = 1
                                LEFT OUTER JOIN ( SELECT    b.dtDateAmended AS EntryDate ,
                                                            CL.lClaimKey ,
                                                            ROW_NUMBER() OVER ( PARTITION BY CL.lClaimKey ORDER BY b.dtDateAmended ASC ) AS RowNumA
                                                  FROM      SRC_LLOYDS_DB.dbo.AuditRows a
                                                            INNER JOIN SRC_LLOYDS_DB.dbo.AuditHeader b ON a.lAuditHeaderKey = b.lAuditHeaderKey
                                                            LEFT JOIN SRC_LLOYDS_DB.dbo.vSecurityUsers c ON c.lSecurityUserKey = b.lSecurityUserKey
                                                            INNER JOIN SRC_LLOYDS_DB.dbo.Claim CL ON CL.lClaimKey = a.lAuditObjectInstanceKey
                                                  WHERE     1 = 1
                                                            AND a.lAuditObjectKey = ( SELECT
                                                              lEntityKey
                                                              FROM
                                                              SRC_LLOYDS_DB.dbo.Entity
                                                              WHERE
                                                              sTable = 'Claim'
                                                              ) --614
                                                            AND b.nAuditObject = 1 -- LEAVE HARDCODED TO 1 WHICH IS TABLE, WE ALSO AUDIT METADATA CHANGE WHICH YOU WILL NOT BE CONCERNED WITH
                                                ) LUPA ON LUPA.lClaimKey = CL.lClaimKey
                                                          AND RowNumA = 1
                                LEFT JOIN SRC_LLOYDS_DB.lkp.LOOKUP_BANK_ACCOUNT lba ON ( PS.lTypeOfTrustFundKey = lba.lTypeOfTrustFundKey
                                                              AND CM.lSettCcyKey = lba.lSettlementCurrencyKey
                                                              )
                                INNER JOIN SRC_LLOYDS_DB.dbo.Typeofreportinglayer rl ON PS.lTypeOfReportingLayerKey = rl.lTypeOfReportingLayerKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.TypeOfProductgroup pg ON pg.lTypeOfProductGroupKey = rl.lTypeOfProductGroupKey
                        WHERE   CM.lTransactionTypeKey = 16       --Fee
                                AND pg.sCode = 'RI'; --assumed only

                UPDATE  EDW_Staging.openbox.tds_ri_claims
                SET     REGT_DT = RIGHT(REGT_DT, 4) + 'M' + LEFT(REGT_DT, 2)
                        + 'D' + SUBSTRING(REGT_DT, 4, 2) ,
                        PYMNT_REQ_DT = RIGHT(PYMNT_REQ_DT, 4) + 'M'
                        + LEFT(PYMNT_REQ_DT, 2) + 'D' + SUBSTRING(PYMNT_REQ_DT,
                                                              4, 2) ,
                        LAST_MOD_TCH_DT = RIGHT(LAST_MOD_TCH_DT, 4) + 'M'
                        + LEFT(LAST_MOD_TCH_DT, 2) + 'D'
                        + SUBSTRING(LAST_MOD_TCH_DT, 4, 2) ,
                        SUN_EXPRT_DT = RIGHT(SUN_EXPRT_DT, 4) + 'M'
                        + LEFT(SUN_EXPRT_DT, 2) + 'D' + SUBSTRING(SUN_EXPRT_DT,
                                                              4, 2) ,
                        ENTR_DT = RIGHT(ENTR_DT, 4) + 'M' + LEFT(ENTR_DT, 2)
                        + 'D' + SUBSTRING(ENTR_DT, 4, 2) ,
                        LOSS_DT = RIGHT(LOSS_DT, 4) + 'M' + LEFT(LOSS_DT, 2)
                        + 'D' + SUBSTRING(LOSS_DT, 4, 2) ,
                        RPRT_DT = RIGHT(RPRT_DT, 4) + 'M' + LEFT(RPRT_DT, 2)
                        + 'D' + SUBSTRING(RPRT_DT, 4, 2) ,
                        DSP_DT = RIGHT(DSP_DT, 4) + 'M' + LEFT(DSP_DT, 2)
                        + 'D' + SUBSTRING(DSP_DT, 4, 2) ,
                        CDNT_CLSD_DT = RIGHT(CDNT_CLSD_DT, 4) + 'M'
                        + LEFT(CDNT_CLSD_DT, 2) + 'D' + SUBSTRING(CDNT_CLSD_DT,
                                                              4, 2) ,
                        PLCY_PRD_FRM = RIGHT(PLCY_PRD_FRM, 4) + 'M'
                        + LEFT(PLCY_PRD_FRM, 2) + 'D' + SUBSTRING(PLCY_PRD_FRM,
                                                              4, 2) ,
                        PLCY_PRD_TO = RIGHT(PLCY_PRD_TO, 4) + 'M'
                        + LEFT(PLCY_PRD_TO, 2) + 'D' + SUBSTRING(PLCY_PRD_TO,
                                                              4, 2) ,
                        LAST_MOD_DT = RIGHT(LAST_MOD_DT, 4) + 'M'
                        + LEFT(LAST_MOD_DT, 2) + 'D' + SUBSTRING(LAST_MOD_DT,
                                                              4, 2);
				

 /*
 --we no longer want to load EDW_Staging.dbo.TIRS_STG_CLM_TDS_Claim - if we do kalido will pick it up and try to populate the TDS
 --RMG 2022
                DELETE  FROM EDW_Staging.dbo.TIRS_STG_CLM_TDS_Claim
                WHERE   CLM_TXN_CD LIKE 'LR%';

                INSERT  INTO EDW_Staging.dbo.TIRS_STG_CLM_TDS_Claim
                        ( CLM_TXN_CD ,
                          TXN_CURR_CD ,
                          STLMT_CURR_CD ,
                          CLM_CURR_CD ,
                          CNTRCT_SEC_NBR ,
                          REGT_DT ,
                          PYMNT_REQ_DT ,
                          LAST_MOD_TCH_DT ,
                          SUN_EXPRT_DT ,
                          ACCNT_YR ,
                          ENTR_DT ,
                          LOSS_DT ,
                          RPRT_DT ,
                          DSP_DT ,
                          CDNT_CLSD_DT ,
                          PLCY_PRD_FRM ,
                          PLCY_PRD_TO ,
                          LAST_MOD_DT ,
                          IDMNT_AMT ,
                          EXPNS_AMT ,
                          CHNG_RESRV ,
                          CHNG_AC_RESRV ,
                          CHNG_LAE ,
                          AWAC_EXPNS ,
                          REC_AMT ,
                          RINST_PREM ,
                          BRKRG ,
                          TAX ,
                          IDMNT_FGU ,
                          EXP_FGU ,
                          CHNG_RES_FGU ,
                          STLMT_AMT ,
                          CHG_TOT_INCURRED ,
                          TOT_PAID ,
                          CLM_CD ,
                          BANK_ACCT_DESC
                         --,source_key
                        )
                        SELECT  CLM_TXN_CD ,
                                TXN_CURR_CD ,
                                STLMT_CURR_CD ,
                                CLM_CURR_CD ,
                                CNTRCT_SEC_NBR ,
                                REGT_DT ,
                                PYMNT_REQ_DT ,
                                LAST_MOD_TCH_DT ,
                                SUN_EXPRT_DT ,
                                ACCNT_YR ,
                                ENTR_DT ,
                                LOSS_DT ,
                                RPRT_DT ,
                                DSP_DT ,
                                CDNT_CLSD_DT ,
                                PLCY_PRD_FRM ,
                                PLCY_PRD_TO ,
                                LAST_MOD_DT ,
                                IDMNT_AMT ,
                                EXPNS_AMT ,
                                CHNG_RESRV ,
                                CHNG_AC_RESRV ,
                                CHNG_LAE ,
                                AWAC_EXPNS ,
                                REC_AMT ,
                                RINST_PREM ,
                                BRKRG ,
                                TAX ,
                                IDMNT_FGU ,
                                EXP_FGU ,
                                CHNG_RES_FGU ,
                                STLMT_AMT ,
                                CHG_TOT_INCURRED ,
                                TOT_PAID ,
                                CLM_CD ,
                                BANK_ACCT_DESC
                           --    ,1 AS source_key
                        FROM    EDW_Staging.openbox.tds_ri_claims;
*/

				/* DAT-127: Hardcoded fix for policy P06791E15B */
				--UPDATE EDW_Staging.openbox.tds_ri_claims
				--SET CNTRCT_SEC_NBR = 'P06791EB201514695'
				--WHERE CNTRCT_SEC_NBR = 'P06791E201513781'

				UPDATE EDW_Staging.openbox.tds_ri_claims
				SET CNTRCT_SEC_NBR = 'P06791E2015B14695'
				WHERE CNTRCT_SEC_NBR = 'P06791EB201514695'

				--similar fix to the above - noticed at part of Phoenix integration
				UPDATE EDW_Staging.openbox.tds_ri_claims
				SET CNTRCT_SEC_NBR   = 'P06791E2015C14698'
				WHERE CNTRCT_SEC_NBR = 'P06791E201514698'

    /*-------------------------------------------------------------------*/
	-- select top 10 * from EDW_Staging.openbox.tds_ri_claims

  --select COUNT(*) from EDW_Staging.openbox.tds_ri_claims
  --select COUNT(DISTINCT CLM_TXN_CD) from EDW_Staging.openbox.tds_ri_claims

    /*
	--remove transactions with no dollar value - is this risky? Could exclude too much? YES!
	-- We need these zero dollar entries as the CLM_TXN_CD is used by other processes - notably EDW_PREPROD.lloyds.TBL_CLAIM_LLYDS which is used in RS_TIRS_CLAIMS
	DELETE from edw_staging.openbox.tds_ri_claims WHERE (
	CAST(ISNULL(IDMNT_AMT, 0.00) as money) + CAST(ISNULL(IDMNT_AMT_Sett, 0.00) as money) + CAST(ISNULL(EXPNS_AMT, 0.00) as money) +	CAST(ISNULL(EXPNS_AMT_Sett, 0.00) as money)
	+ CAST(ISNULL(CHNG_RESRV, 0.00) as money) + CAST(ISNULL(CHNG_RESRV_Sett, 0.00) as money) + CAST(ISNULL(CHNG_AC_RESRV, 0.00) as money) + CAST(ISNULL(CHNG_AC_RESRV_Sett, 0.00) as money)
	+ CAST(ISNULL(CHNG_LAE, 0.00) as money) + CAST(ISNULL(CHNG_LAE_Sett, 0.00) as money) + CAST(ISNULL(AWAC_EXPNS, 0.00) as money) + CAST(ISNULL(AWAC_EXPNS_Sett, 0.00) as money) + CAST(ISNULL(REC_AMT, 0.00) as money)
	+ CAST(ISNULL(REC_AMT_Sett, 0.00) as money) + CAST(ISNULL(RINST_PREM, 0.00) as money) + CAST(ISNULL(RINST_PREM_Sett, 0.00) as money) + CAST(ISNULL(BRKRG, 0.00) as money)
	+ CAST(ISNULL(BRKRG_Sett, 0.00) as money) + CAST(ISNULL(TAX, 0.00) as money) + CAST(ISNULL(TAX_Sett, 0.00) as money) + CAST(ISNULL(IDMNT_FGU, 0.00) as money) + CAST(ISNULL(IDMNT_FGU_Sett, 0.00) as money)
	+ CAST(ISNULL(EXP_FGU, 0.00) as money) + CAST(ISNULL(EXP_FGU_Sett, 0.00) as money) + CAST(ISNULL(CHNG_RES_FGU, 0.00) as money) + CAST(ISNULL(CHNG_RES_FGU_Sett, 0.00) as money)
	+ CAST(ISNULL(STLMT_AMT, 0.00) as money) + CAST(ISNULL(STLMT_AMT_Sett, 0.00) as money) + CAST(ISNULL(CHG_TOT_INCURRED, 0.00) as money) + CAST(ISNULL(CHG_TOT_INCURRED_Sett, 0.00) as money)
	+ CAST(ISNULL(TOT_PAID, 0.00) as money) + CAST(ISNULL(TOT_PAID_Sett, 0.00) as money)) = 0
	*/

    UPDATE EDW_Staging.openbox.tds_ri_claims
    SET hash_byte_audit_number = CAST(HASHBYTES(
                                                   'MD5',
                                                   CONCAT(
                                                             CLM_CD,
															 CLM_TXN_CD,
															 CNTRCT_SEC_NBR
                                                         )
                                               ) AS VARCHAR(32)),
        concatenated_audit_string = CONCAT(
                                              CLM_CD,
                                              '_',
                                              CLM_TXN_CD,
                                              '_',
                                              CNTRCT_SEC_NBR
                                          )
        , source_key = 1
	   WHERE 1=1

    UPDATE EDW_Staging.openbox.tds_ri_claims
    SET TRANSACTION_REFERENCE = concatenated_audit_string
                                                                                                
                                /*Gather info for etl_controller*/
                                                
                SET @vn_rows_processed = ROWCOUNT_BIG();
                SET @vn_last_processed_event_id = SCOPE_IDENTITY();
                SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;
                SELECT  @vn_max_event_id = ISNULL(@vn_last_processed_event_id,
                                                  @vn_max_event_id);
			                                         
                SELECT  @vdt_data_datetime = ( SELECT   sql_date
                                               FROM     ETL.dbo.day
                                               WHERE    today = 1
                                             );    

											/*Update etl_controller:*/
			                       
                EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
                    @pn_rows_processed = @vn_rows_processed,
                    @pdt_data_datetime = @vdt_data_datetime,
                    @pdt_process_start_datetime = @vdt_process_start_datetime,
                    @pdt_process_end_datetime = @vdt_process_end_datetime,
                    @pn_error_number = @vn_error, @ps_comment = NULL,
                    @pn_max_processed_event_id = @vn_max_event_id;                                                                                     
                                                                                                
                COMMIT TRANSACTION; 

            END TRY

            BEGIN CATCH
        
                IF @@TRANCOUNT > 0
                    BEGIN
                        ROLLBACK TRANSACTION;
                    END;

                SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;

                SET @vs_user_message = 'Error: Loading destination_table_name between '
                    + CAST(@vn_last_processed_event_id + 1 AS VARCHAR)
                    + ' and ' + CAST(@vn_max_event_id AS VARCHAR) + '.';

                                /*Update etl_controller:*/

                EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
                    @pn_rows_processed = @vn_rows_processed,
                    @pdt_process_start_datetime = @vdt_process_start_datetime,
                    @pdt_data_datetime = @vdt_data_datetime,
                    @pdt_process_end_datetime = @vdt_process_end_datetime,
                    @pn_error_number = @vn_error,
                    @ps_comment = @vs_user_message,
                    @pn_max_processed_event_id = @vn_max_event_id;
            
                                /*Log error in error_log table */

                EXEC ETL.dbo.insert_error_log @process_name = @vs_process_name,
                    @object_name = @vs_object_name,
                    @user_message = @vs_user_message, @status = 0,
                    @remedy = 'Contact EDW team';

                                /*Raise error to SQL Agent*/

                SET @vs_user_message = ERROR_MESSAGE();
                SET @vn_error_severity = ERROR_SEVERITY();
                SET @vn_error_state = ERROR_STATE();

                RAISERROR ( @vs_user_message, @vn_error_severity, @vn_error_state );

            END CATCH;     

        END;




