-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_tds_ri_financials


CREATE PROCEDURE openbox.usp_load_tds_ri_financials
AS
    SET NOCOUNT ON;
	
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

    BEGIN TRY 

        BEGIN TRANSACTION; 


        TRUNCATE TABLE EDW_Staging.openbox.tds_ri_financials;

        WITH    CTE_Written_Premium
                  AS ( SELECT   lPolicySectionKey = SD.lpolicysectionkey ,
                                lOriginalPolicySectionKey = PS.lOriginalPolicySectionKey ,
                                lPolicyLiabilityKey = PL.lPolicyLiabilityKey ,
                                lPolicyLiabilityDeductionKey = 0 ,
                                lPolicyActivityKey = PA.lPolicyActivityKey ,
                                CNTRCT_SEC_NBR = SD.CNTRCT_SEC_NBR ,
                                CNTRCT_PREM_CURR_CD = pcurrency.OrigCurrencyCode ,
                                CNTRCT_EST_PREM = CAST(0 AS DECIMAL(22, 2)) ,
                                CNTRCT_EST_NET_PREM = CAST(0 AS DECIMAL(22, 2)) ,
                                CNTRCT_AWAC_EST_PREM = CAST(0 AS DECIMAL(22, 2)) ,
                                CNTRCT_AWAC_EST_NET_PREM = CAST(0 AS DECIMAL(22,
                                                              2)) ,
                                CNTRCT_EXCHANGE_RATE = CAST(0 AS DECIMAL(22, 9)) ,
                                CNTRCT_BRKRG_FEE = CAST(0 AS DECIMAL(22, 2)) ,
                                CNTRCT_AWAC_BRKRG_FEE = CAST(0 AS DECIMAL(22,
                                                              2)) ,
                                PREM_CURR_CD = currency.OrigCurrencyCode ,

								ADJ_DT_FROM = CAST(SD.ADJ_DT_FROM as datetime) ,
								ADJ_DT_TO = CAST(SD.ADJ_DT_TO as datetime) ,
								/*
                                ADJ_DT_FROM = RIGHT(SD.ADJ_DT_FROM, 4) + 'M'
                                + LEFT(SD.ADJ_DT_FROM, 2) + 'D'
                                + SUBSTRING(SD.ADJ_DT_FROM, 4, 2) ,
                                ADJ_DT_TO = RIGHT(SD.ADJ_DT_FROM, 4) + 'M'
                                + LEFT(SD.ADJ_DT_FROM, 2) + 'D'
                                + SUBSTRING(SD.ADJ_DT_FROM, 4, 2) ,
                                */
								SUBJ_PREM = 0 ,
                                EST_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                     OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                     OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                     OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                THEN 0
                                                ELSE CAST(( (PL.dTotalRatedPremium100) ) AS DECIMAL(22,
                                                              2))
                                           END ,
                                AWAC_EST_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                     THEN 0
                                                     ELSE CAST(( ( PS.dActualEstimatedLinePC
                                                              / 100 )
                                                              * ( PL.dTotalRatedPremium100 ) ) AS DECIMAL(22,
                                                              2))
                                                END ,
                                DPST_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                      OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                      OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                      OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                 THEN 0
                                                 ELSE CAST(PL.dVersionDepositPremium100 AS DECIMAL(22,
                                                              2))
                                            END ,
                                AWAC_DPST_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                           OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                           OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                           OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                      THEN 0
                                                      ELSE CAST(PL.dVersionDepositPremiumShareW AS DECIMAL(22,
                                                              2))
                                                 END ,
                                FLAT_MIN_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                     THEN 0
                                                     ELSE CAST(PL.dVersionMinimumPremium100 AS DECIMAL(22,
                                                              2))
                                                END ,
                                AWAC_FLAT_MIN_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                          THEN 0
                                                          ELSE CAST(PL.dVersionMinimumPremiumShareW AS DECIMAL(22,
                                                              2))
                                                     END ,
                                INIT_EST_PREM = 0 ,
                                BRKRG_FEE = 0 ,
                                AWAC_BRKRG_FEE = 0 ,
                                SUBJ_PREM_USD = 0 ,
                                EST_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                         OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                         OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                         OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                         OR dLiabilityPremiumROE = 0
                                                    THEN 0
                                                    ELSE CAST(( ( 1
                                                              / dLiabilityPremiumROE )
                                                              * ( PL.dTotalRatedPremium100 ) ) AS DECIMAL(22,
                                                              2))
                                               END ,
                                AWAC_EST_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                              OR dLiabilityPremiumROE = 0
                                                         THEN 0
                                                         ELSE CAST(( ( PS.dActualEstimatedLinePC
                                                              / ( PL.dLiabilityPremiumROE
                                                              * 100 ) )
                                                              * ( PL.dTotalRatedPremium100 ) ) AS DECIMAL(22,
                                                              2))
                                                    END ,
                                DPST_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                          OR dLiabilityPremiumROE = 0
                                                     THEN 0
                                                     ELSE CAST(( PL.dVersionDepositPremium100
                                                              / PL.dLiabilityPremiumROE ) AS DECIMAL(22,
                                                              2))
                                                END ,
                                AWAC_DPST_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                              OR dLiabilityPremiumROE = 0
                                                          THEN 0
                                                          ELSE CAST(( PL.dVersionMinimumPremiumShareW
                                                              / PL.dLiabilityPremiumROE ) AS DECIMAL(22,
                                                              2))
                                                     END ,
                                FLAT_MIN_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                              OR dLiabilityPremiumROE = 0
                                                         THEN 0
                                                         ELSE CAST(( PL.dVersionMinimumPremium100
                                                              / PL.dLiabilityPremiumROE ) AS DECIMAL(22,
                                                              2))
                                                    END ,
                                AWAC_FLAT_MIN_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                              OR dLiabilityPremiumROE = 0
                                                              THEN 0
                                                              ELSE CAST(( PL.dVersionMinimumPremiumShareW
                                                              / PL.dLiabilityPremiumROE ) AS DECIMAL(22,
                                                              2))
                                                         END ,
                                INIT_EST_PREM_USD = '0' ,
                                BRKRG_FEE_USD = '0' ,
                                AWAC_BRKRG_FEE_USD = '0' ,
                                AWAC_EST_NET_PREM = 0 ,
                                AWAC_EST_NET_PREM_USD = 0 ,
                                EST_NET_PREM = 0 ,
                                EST_NET_PREM_USD = 0 ,
                                REV_CD_CD = 'PRM' ,---premium,
                                REV_CD_DESC = 'Premium' ,
                                REV_CD_PCT = CAST(dDeductionsPC AS DECIMAL(5,
                                                              2)) ,
                                WRTN_LN_PCT = CAST(ISNULL(PS.dWrittenLinePC, 0) AS DECIMAL(5,
                                                              2)) ,
                                EST_LN_PCT = CAST(ISNULL(PS.dActualEstimatedLinePC,
                                                         0) AS DECIMAL(5, 2)) ,
                                AUDIT_NBR = CONVERT(VARCHAR, PL.lPolicyLiabilityKey) ,---this has to change
                                ORIG_EXCHANGE_RATE = CAST(PL.dLiabilityPremiumROE AS DECIMAL(22,
                                                              9)) ,
                                CURR_EXCHANGE_RATE = CAST(currency.DROE AS DECIMAL(22,
                                                              9)) ,
                                EXPOS_CNTRY_CD = ISNULL(country.CountryCode, '-9999') ,
                                EXPOS_CNTRY_NM = ISNULL(country.CountryName , 'UNCODED') ,
                                SGN_LN_PCT = ISNULL(PS.dActualSignedLinePC, 0) ,
                                ACTL_SGN_LN_PCT = ISNULL(PS.dSignedLinePC, 0) ,
                                ACTL_SGN_ORDER_PCT = ISNULL(PS.dSignedOrderPC,
                                                            0)
                       FROM     EDW_Staging.openbox.ContractSection SD
                                INNER JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON SD.lpolicysectionkey = PS.lPolicySectionKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.PolicyLiability PL ON PL.lPolicySectionKey = SD.lpolicysectionkey
                                INNER JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON PA.lPolicyActivityKey = PS.lPolicyActivityKey
                                LEFT JOIN EDW_Staging.openbox.OriginalCurrency currency ON PL.lLiabilityPremiumCcyKey = currency.lcurrencykey
                                LEFT JOIN EDW_Staging.openbox.OriginalCurrency pcurrency ON PA.lPolicyActivityCurrencyKey = pcurrency.lcurrencykey
                                LEFT JOIN EDW_Staging.openbox.DomicileCountry country ON PL.lCountryKey = country.lCountryKey
                       UNION ALL
/**************************
Deductions
**************************/
                       SELECT   lPolicySectionKey = SD.lpolicysectionkey ,
                                lOriginalPolicySectionKey = PS.lOriginalPolicySectionKey ,
                                lPolicyLiabilityKey = PL.lPolicyLiabilityKey ,
                                lPolicyLiabilityDeductionKey = PLD.lPolicyLiabilityDeductionKey ,
                                lPolicyActivityKey = PA.lPolicyActivityKey ,
                                CNTRCT_SEC_NBR = SD.CNTRCT_SEC_NBR ,
                                CNTRCT_PREM_CURR_CD = pcurrency.OrigCurrencyCode ,
                                CNTRCT_EST_PREM = CAST(0 AS DECIMAL(22, 2)) ,
                                CNTRCT_EST_NET_PREM = CAST(0 AS DECIMAL(22, 2)) ,
                                CNTRCT_AWAC_EST_PREM = CAST(0 AS DECIMAL(22, 2)) ,
                                CNTRCT_AWAC_EST_NET_PREM = CAST(0 AS DECIMAL(22,
                                                              2)) ,
                                CNTRCT_EXCHANGE_RATE = CAST(0 AS DECIMAL(22, 9)) ,
                                CNTRCT_BRKRG_FEE = CAST(0 AS DECIMAL(22, 2)) ,
                                CNTRCT_AWAC_BRKRG_FEE = CAST(0 AS DECIMAL(22,
                                                              2)) ,
                                PREM_CURR_CD = currency.OrigCurrencyCode ,
                                
								ADJ_DT_FROM = CAST(SD.ADJ_DT_FROM as datetime) ,
								ADJ_DT_TO = CAST(SD.ADJ_DT_TO as datetime) ,

								/*
								ADJ_DT_FROM = RIGHT(SD.ADJ_DT_FROM, 4) + 'M'
                                + LEFT(SD.ADJ_DT_FROM, 2) + 'D'
                                + SUBSTRING(SD.ADJ_DT_FROM, 4, 2) ,
                                
								ADJ_DT_TO = RIGHT(SD.ADJ_DT_FROM, 4) + 'M'
                                + LEFT(SD.ADJ_DT_FROM, 2) + 'D'
                                + SUBSTRING(SD.ADJ_DT_FROM, 4, 2) ,
                                */

								SUBJ_PREM = 0 ,
                                EST_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                     OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                     OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                     OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                     OR PS.dActualEstimatedLinePC = 0
                                                THEN 0
                                                ELSE ( ( CASE PLD.bAddition
                                                           WHEN -1 THEN 1
                                                           ELSE -1
                                                         END )
                                                       * CAST(( PLD.dDeductionAmountW
                                                              * 100 )
                                                       / PS.dActualEstimatedLinePC AS DECIMAL(22,
                                                              2)) )
                                           END ,
                                AWAC_EST_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                          OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                     THEN 0
                                                     ELSE ( ( CASE PLD.bAddition
                                                              WHEN -1 THEN 1
                                                              ELSE -1
                                                              END )
                                                            * CAST(PLD.dDeductionAmountW AS DECIMAL(22,
                                                              2)) )
                                                END ,
                                DPST_PREM = 0 ,
                                AWAC_DPST_PREM = 0 ,
                                FLAT_MIN_PREM = 0 ,
                                AWAC_FLAT_MIN_PREM = 0 ,
                                INIT_EST_PREM = 0 ,
                                BRKRG_FEE = 0 ,
                                AWC_BRKRG_FEE = 0 ,
                                SUBJ_PREM_USD = 0 ,
                                EST_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                         OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                         OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                         OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                         OR PS.dActualEstimatedLinePC = 0
                                                    THEN 0
                                                    ELSE ( ( CASE PLD.bAddition
                                                              WHEN -1 THEN 1
                                                              ELSE -1
                                                             END )
                                                           * CAST(( ( PLD.dDeductionAmountW
                                                              * 100 )
                                                              / PS.dActualEstimatedLinePC
                                                              / PLD.dPolicyInterestDeductionROE ) AS DECIMAL(22,
                                                              2)) )
                                               END ,
                                AWAC_EST_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                              OR PLD.dPolicyInterestDeductionROE = 0
                                                         THEN 0
                                                         ELSE ( ( CASE PLD.bAddition
                                                              WHEN -1 THEN 1
                                                              ELSE -1
                                                              END )
                                                              * CAST(( PLD.dDeductionAmountW
                                                              / PLD.dPolicyInterestDeductionROE ) AS DECIMAL(22,
                                                              2)) )
                                                    END ,
                                DPST_PREM_USD = 0 ,
                                AWAC_DPST_PREM_USD = 0 ,
                                FLAT_MIN_PREM_USD = 0 ,
                                AWAC_FLAT_MIN_PREM_USD = 0 ,
                                INIT_EST_PREM_USD = '0' ,
                                BRKRG_FEE_USD = '0' ,
                                AWAC_BRKRG_FEE_USD = '0' ,
                                AWAC_EST_NET_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                         THEN 0
                                                         ELSE ( ( CASE PLD.bAddition
                                                              WHEN -1 THEN 1
                                                              ELSE -1
                                                              END )
                                                              * CAST(PLD.dDeductionAmountW AS DECIMAL(22,
                                                              2)) )
                                                    END ,
                                AWAC_EST_NET_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                              OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                              OR PLD.dPolicyInterestDeductionROE = 0
                                                             THEN 0
                                                             ELSE ( ( CASE PLD.bAddition
                                                              WHEN -1 THEN 1
                                                              ELSE -1
                                                              END )
                                                              * CAST(( PLD.dDeductionAmountW
                                                              / PLD.dPolicyInterestDeductionROE ) AS DECIMAL(22,
                                                              2)) )
                                                        END ,
                                EST_NET_PREM = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                         OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                         OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                         OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                         OR PS.dActualEstimatedLinePC = 0
                                                    THEN 0
                                                    ELSE ( ( CASE PLD.bAddition
                                                              WHEN -1 THEN 1
                                                              ELSE -1
                                                             END )
                                                           * CAST(( PLD.dDeductionAmountW
                                                              * 100 )
                                                           / PS.dActualEstimatedLinePC AS DECIMAL(22,
                                                              2)) )
                                               END ,
                                EST_NET_PREM_USD = CASE WHEN SD.CNTRCT_SEC_STATUS = 'VOID'
                                                             OR SD.CNTRCT_SEC_STATUS LIKE 'Submission%'
                                                             OR SD.CNTRCT_SEC_STATUS LIKE 'Quote%'
                                                             OR SD.CNTRCT_SEC_STATUS LIKE 'Declined%'
                                                             OR PS.dActualEstimatedLinePC = 0
                                                             OR PLD.dPolicyInterestDeductionROE = 0
                                                        THEN 0
                                                        ELSE ( ( CASE PLD.bAddition
                                                              WHEN -1 THEN 1
                                                              ELSE -1
                                                              END )
                                                              * CAST(( ( PLD.dDeductionAmountW
                                                              * 100 )
                                                              / PS.dActualEstimatedLinePC
                                                              / PLD.dPolicyInterestDeductionROE ) AS DECIMAL(22,
                                                              2)) )
                                                   END ,
                                REV_CD_CD = COALESCE(TOD.RevenueCode, '-9999') ,
                                REV_CD_DESC = COALESCE(TOD.RevenueCodeName,
                                                       'Uncoded') ,
                                REV_CD_PCT = CAST(ISNULL(PLD.DeductionPC, 0) AS DECIMAL(5,
                                                              2)) ,
                                WRTN_LN_PCT = CAST(ISNULL(PS.dWrittenLinePC, 0) AS DECIMAL(5,
                                                              2)) ,
                                EST_LN_PCT = CAST(ISNULL(PS.dActualEstimatedLinePC,
                                                         0) AS DECIMAL(5, 2)) ,
                                AUDIT_NBR = CAST(( CONVERT(VARCHAR, PL.lPolicyLiabilityKey)
                                                   + REPLICATE('0',
                                                              10
                                                              - LEN(CONVERT(VARCHAR, PLD.lPolicyDeductionKey)))
                                                   + CONVERT(VARCHAR, PLD.lPolicyDeductionKey) ) AS DECIMAL(20,
                                                              2)) ,---this has to change
                                ORIG_EXCHANGE_RATE = CAST(PLD.dPolicyInterestDeductionROE AS DECIMAL(22,
                                                              9)) ,
                                CURR_EXCHANGE_RATE = CAST(currency.DROE AS DECIMAL(22,
                                                              9)) ,
                                EXPOS_CNTRY_CD = country.CountryCode ,
                                EXPOS_CNTRY_NM = country.CountryName ,
                                SGN_LN_PCT = ISNULL(PS.dActualSignedLinePC, 0) ,
                                ACTL_SGN_LN_PCT = ISNULL(PS.dSignedLinePC, 0) ,
                                ACTL_SGN_ORDER_PCT = ISNULL(PS.dSignedOrderPC,
                                                            0)
                       FROM     EDW_Staging.openbox.ContractSection SD
                                INNER JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON SD.lpolicysectionkey = PS.lPolicySectionKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.PolicyLiability PL ON PL.lPolicySectionKey = SD.lpolicysectionkey
                                JOIN SRC_LLOYDS_DB.dbo.PolicyLiabilityDeduction PLD ON PL.lPolicyLiabilityKey = PLD.lPolicyLiabilityKey
                                INNER JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON PA.lPolicyActivityKey = PS.lPolicyActivityKey
                                LEFT JOIN EDW_Staging.openbox.OriginalCurrency pcurrency ON PA.lPolicyActivityCurrencyKey = pcurrency.lcurrencykey
                                LEFT JOIN EDW_Staging.openbox.DomicileCountry country ON PL.lCountryKey = country.lCountryKey
                                LEFT JOIN EDW_Staging.openbox.OriginalCurrency currency ON PLD.lPolicyInterestDeductionCcyKey = currency.lcurrencykey
                                LEFT JOIN EDW_Staging.openbox.RevenueCode TOD ON PLD.lTypeOfDeductionKey = TOD.lTypeOfDeductionKey
                     )

            INSERT  INTO EDW_Staging.openbox.tds_ri_financials
                    ( lPolicySectionKey ,
                      lOriginalPolicySectionKey ,
                      lPolicyLiabilityKey ,
                      lPolicyLiabilityDeductionKey ,
                      lPolicyActivityKey ,
                      CNTRCT_SEC_NBR ,
                      CNTRCT_PREM_CURR_CD ,
                      CNTRCT_EST_PREM ,
                      CNTRCT_EST_NET_PREM ,
                      CNTRCT_AWAC_EST_PREM ,
                      CNTRCT_AWAC_EST_NET_PREM ,
                      CNTRCT_EXCHANGE_RATE ,
                      CNTRCT_BRKRG_FEE ,
                      CNTRCT_AWAC_BRKRG_FEE ,
                      PREM_CURR_CD ,
                      ADJ_DT_FROM ,
                      ADJ_DT_TO ,
                      SUBJ_PREM ,
                      EST_PREM ,
                      AWAC_EST_PREM ,
                      DPST_PREM ,
                      AWAC_DPST_PREM ,
                      FLAT_MIN_PREM ,
                      AWAC_FLAT_MIN_PREM ,
                      INIT_EST_PREM ,
                      BRKRG_FEE ,
                      AWAC_BRKRG_FEE ,
                      SUBJ_PREM_USD ,
                      EST_PREM_USD ,
                      AWAC_EST_PREM_USD ,
                      DPST_PREM_USD ,
                      AWAC_DPST_PREM_USD ,
                      FLAT_MIN_PREM_USD ,
                      AWAC_FLAT_MIN_PREM_USD ,
                      INIT_EST_PREM_USD ,
                      BRKRG_FEE_USD ,
                      AWAC_BRKRG_FEE_USD ,
                      AWAC_EST_NET_PREM ,
                      AWAC_EST_NET_PREM_USD ,
                      EST_NET_PREM ,
                      EST_NET_PREM_USD ,
                      REV_CD_CD ,
                      REV_CD_DESC ,
                      REV_CD_PCT ,
                      WRTN_LN_PCT ,
                      EST_LN_PCT ,
                      AUDIT_NBR ,
                      ORIG_EXCHANGE_RATE ,
                      CURR_EXCHANGE_RATE ,
                      EXPOS_CNTRY_CD ,
                      EXPOS_CNTRY_NM ,
                      SGN_LN_PCT ,
                      ACTL_SGN_LN_PCT ,
                      ACTL_SGN_ORDER_PCT	
                      , source_key
                    )
                    SELECT  lPolicySectionKey ,
                            lOriginalPolicySectionKey ,
                            lPolicyLiabilityKey ,
                            lPolicyLiabilityDeductionKey ,
                            lPolicyActivityKey ,
                            CNTRCT_SEC_NBR ,
                            CNTRCT_PREM_CURR_CD ,
                            CNTRCT_EST_PREM ,
                            CNTRCT_EST_NET_PREM ,
                            CNTRCT_AWAC_EST_PREM ,
                            CNTRCT_AWAC_EST_NET_PREM ,
                            CNTRCT_EXCHANGE_RATE ,
                            CNTRCT_BRKRG_FEE ,
                            CNTRCT_AWAC_BRKRG_FEE ,
                            PREM_CURR_CD ,
                            ADJ_DT_FROM ,
                            ADJ_DT_TO ,
                            SUBJ_PREM ,
                            EST_PREM ,
                            AWAC_EST_PREM ,
                            DPST_PREM ,
                            AWAC_DPST_PREM ,
                            FLAT_MIN_PREM ,
                            AWAC_FLAT_MIN_PREM ,
                            INIT_EST_PREM ,
                            BRKRG_FEE ,
                            AWAC_BRKRG_FEE ,
                            SUBJ_PREM_USD ,
                            EST_PREM_USD ,
                            AWAC_EST_PREM_USD ,
                            DPST_PREM_USD ,
                            AWAC_DPST_PREM_USD ,
                            FLAT_MIN_PREM_USD ,
                            AWAC_FLAT_MIN_PREM_USD ,
                            INIT_EST_PREM_USD ,
                            BRKRG_FEE_USD ,
                            AWAC_BRKRG_FEE_USD ,
                            AWAC_EST_NET_PREM ,
                            AWAC_EST_NET_PREM_USD ,
                            EST_NET_PREM ,
                            EST_NET_PREM_USD ,
                            REV_CD_CD ,
                            REV_CD_DESC ,
                            REV_CD_PCT ,
                            WRTN_LN_PCT ,
                            EST_LN_PCT ,
                            AUDIT_NBR ,
                            ORIG_EXCHANGE_RATE ,
                            CURR_EXCHANGE_RATE ,
                            EXPOS_CNTRY_CD ,
                            EXPOS_CNTRY_NM ,
                            SGN_LN_PCT ,
                            ACTL_SGN_LN_PCT ,
                            ACTL_SGN_ORDER_PCT
                            , source_key = 1
                    FROM    CTE_Written_Premium;
  

/********************
UPDATE NET AMOUNTS
********************/

        UPDATE  TDS
        SET     AWAC_EST_NET_PREM = AWAC_EST_PREM + ISNULL(DED.DeductionOrig,
                                                           0) ,
                AWAC_EST_NET_PREM_USD = AWAC_EST_PREM_USD
                + ISNULL(DED.DeductionUSD, 0) ,
                EST_NET_PREM = EST_PREM + ISNULL(DED.DeductionCentPercentOrig,
                                                 0) ,
                EST_NET_PREM_USD = EST_PREM_USD
                + ISNULL(DED.DeductionCentPercentUSD, 0)
        FROM    EDW_Staging.openbox.tds_ri_financials TDS
                LEFT JOIN ( SELECT  lPolicyLiabilityKey ,
                                    SUM(AWAC_EST_PREM) AS DeductionOrig ,
                                    SUM(AWAC_EST_PREM_USD) AS DeductionUSD ,
                                    SUM(EST_PREM) AS DeductionCentPercentOrig ,
                                    SUM(EST_PREM_USD) AS DeductionCentPercentUSD
                            FROM    EDW_Staging.openbox.tds_ri_financials TDS
                            WHERE   lPolicyLiabilityDeductionKey <> 0
	--and sectionreference='P00064H10AA'
                            GROUP BY lPolicyLiabilityKey
                          ) DED ON TDS.lPolicyLiabilityKey = DED.lPolicyLiabilityKey
        WHERE   TDS.lPolicyLiabilityDeductionKey = 0;


/**********************************
Update BRKRG_FEE for PRM rows
***********************************/
        UPDATE  TDS
        SET     BRKRG_FEE_USD = v_Brokerage.BRKRG_FEE_USD ,
                AWAC_BRKRG_FEE_USD = v_Brokerage.AWAC_BRKRG_FEE_USD ,
                BRKRG_FEE = CAST(( v_Brokerage.BRKRG_FEE_USD
                                   * TDS.CURR_EXCHANGE_RATE ) AS DECIMAL(22, 2)) ,
                AWAC_BRKRG_FEE = CAST(( v_Brokerage.AWAC_BRKRG_FEE_USD
                                        * TDS.CURR_EXCHANGE_RATE ) AS DECIMAL(22,
                                                              2))
        FROM    EDW_Staging.openbox.tds_ri_financials TDS
                JOIN ( SELECT   lPolicyLiabilityKey ,
                                SUM(EST_PREM_USD) AS BRKRG_FEE_USD ,
                                SUM(AWAC_EST_PREM_USD) AS AWAC_BRKRG_FEE_USD
                       FROM     EDW_Staging.openbox.tds_ri_financials
                       WHERE    REV_CD_CD IN ('LR19', 'LR42')---Code for Brokerage Deduction
                       GROUP BY lPolicyLiabilityKey
                     ) v_Brokerage ON TDS.lPolicyLiabilityKey = v_Brokerage.lPolicyLiabilityKey
        WHERE   REV_CD_CD = 'PRM';


        UPDATE  TDS
        SET     CNTRCT_EST_PREM = CASE WHEN TDS.CNTRCT_PREM_CURR_CD <> TDS.PREM_CURR_CD
                                       THEN ( TDS.EST_PREM_USD * PA.dROE )
                                       ELSE TDS.EST_PREM
                                  END ,
                CNTRCT_EST_NET_PREM = CASE WHEN TDS.CNTRCT_PREM_CURR_CD <> TDS.PREM_CURR_CD
                                           THEN ( TDS.EST_NET_PREM_USD
                                                  * PA.dROE )
                                           ELSE TDS.EST_NET_PREM
                                      END ,
                CNTRCT_AWAC_EST_PREM = CASE WHEN TDS.CNTRCT_PREM_CURR_CD <> TDS.PREM_CURR_CD
                                            THEN ( TDS.AWAC_EST_PREM_USD
                                                   * PA.dROE )
                                            ELSE TDS.AWAC_EST_PREM
                                       END ,
                CNTRCT_AWAC_EST_NET_PREM = CASE WHEN TDS.CNTRCT_PREM_CURR_CD <> TDS.PREM_CURR_CD
                                                THEN ( TDS.AWAC_EST_NET_PREM_USD
                                                       * PA.dROE )
                                                ELSE TDS.AWAC_EST_NET_PREM
                                           END ,
                CNTRCT_BRKRG_FEE = CASE WHEN TDS.CNTRCT_PREM_CURR_CD <> TDS.PREM_CURR_CD
                                        THEN ( TDS.BRKRG_FEE_USD * PA.dROE )
                                        ELSE TDS.BRKRG_FEE
                                   END ,
                CNTRCT_AWAC_BRKRG_FEE = CASE WHEN TDS.CNTRCT_PREM_CURR_CD <> TDS.PREM_CURR_CD
                                             THEN ( TDS.AWAC_BRKRG_FEE_USD
                                                    * PA.dROE )
                                             ELSE TDS.AWAC_BRKRG_FEE
                                        END        
        FROM    EDW_Staging.openbox.tds_ri_financials TDS
                JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON PA.lPolicyActivityKey = TDS.lPolicyActivityKey
        WHERE   AWAC_EST_PREM <> 0;

        UPDATE  TDS
        SET     CNTRCT_EXCHANGE_RATE = TOT_PLCY_WRITTEN_PREMIUM_ORIG
                / TOT_WRITTEN_PREMIUM_USD
        FROM    EDW_Staging.openbox.tds_ri_financials TDS
                JOIN ( SELECT   lPolicySectionKey ,
                                SUM(CNTRCT_AWAC_EST_PREM) AS TOT_PLCY_WRITTEN_PREMIUM_ORIG ,
                                SUM(AWAC_EST_PREM_USD) AS TOT_WRITTEN_PREMIUM_USD
                       FROM     EDW_Staging.openbox.tds_ri_financials
                       GROUP BY lPolicySectionKey
                     ) TDSPLCY ON TDS.lPolicySectionKey = TDSPLCY.lPolicySectionKey
        WHERE   TOT_WRITTEN_PREMIUM_USD <> 0;	



    UPDATE EDW_Staging.openbox.tds_ri_financials
    SET hash_byte_audit_number = CAST(HASHBYTES(
                                                   'MD5',
                                                   CONCAT(
                                                             CNTRCT_SEC_NBR, AUDIT_NBR
                                                         )
                                               ) AS VARCHAR(32)),
        concatenated_audit_string = CONCAT(
                                              CNTRCT_SEC_NBR,
                                              '_',
                                              AUDIT_NBR
                                          )
	   WHERE 1=1
					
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

        SET @vs_user_message = 'Error: Loading table_name between '
            + CAST(@vn_last_processed_event_id + 1 AS VARCHAR) + ' and '
            + CAST(@vn_max_event_id AS VARCHAR) + '.';

		/*Update etl_controller:*/

        EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
            @pn_rows_processed = @vn_rows_processed,
            @pdt_process_start_datetime = @vdt_process_start_datetime,
            @pdt_data_datetime = @vdt_data_datetime,
            @pdt_process_end_datetime = @vdt_process_end_datetime,
            @pn_error_number = @vn_error, @ps_comment = @vs_user_message,
            @pn_max_processed_event_id = @vn_max_event_id;
            
		/*Log error in error_log table */

        EXEC ETL.dbo.insert_error_log @process_name = @vs_process_name,
            @object_name = @vs_object_name, @user_message = @vs_user_message,
            @status = 0, @remedy = 'Contact EDW team';

		/*Raise error to SQL Agent*/

        SET @vs_user_message = ERROR_MESSAGE();
        SET @vn_error_severity = ERROR_SEVERITY();
        SET @vn_error_state = ERROR_STATE();

        RAISERROR ( @vs_user_message, @vn_error_severity, @vn_error_state );

    END CATCH;	

